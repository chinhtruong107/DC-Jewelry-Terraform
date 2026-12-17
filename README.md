# DCJewelry AWS Infrastructure

AWS infrastructure for the **DCJewelry** e-commerce application, provisioned with Terraform. The application runs on Amazon EKS, and Jenkins on the Control Node builds and releases it.

The previous self-managed K3s version is in the Git history before the EKS migration.

## Two stacks

| Stack | Folder | Contains | Lifetime |
| --- | --- | --- | --- |
| Foundation | repository root | VPC, RDS, Control Node, ECR, PMM, alarms | Kept |
| EKS | `eks/` | EKS cluster, nodes, add-ons, public load balancer | Created and destroyed on demand |

Each stack has its own state, so destroying EKS never touches the database. Apply the foundation first; destroy EKS first.

## Architecture

```text
VPC 10.0.0.0/16 (ap-southeast-1)

  Public subnet 1 (AZ 1)            Public subnet 2 (AZ 2)
    NAT Gateway                       Control Node + Elastic IP
    Network Load Balancer + EIP         Ansible, kubectl, Jenkins

  Private subnet 1 (AZ 1)           Private subnet 2 (AZ 2)
    EKS node                          EKS node
                                      PMM Server
    RDS MySQL 8.4 (subnet group spans both private subnets)
```

### Traffic flows

```text
Internet user -> NLB :80/:443 -> Traefik NodePort :30080/:30443 -> Pods -> RDS :3306
Administrator -> SSH :22 -> Control Node -> private EKS API :443
Administrator -> SSH tunnel -> Control Node -> PMM Server :443
Jenkins       -> ECR (push) and EKS (deploy), using the Control Node IAM role
EKS nodes     -> ECR (pull)
CloudWatch Alarm -> SNS -> Lambda -> Telegram
```

The EKS API has no public endpoint, so `kubectl` works only from the Control Node.

## Directory structure

```text
.
|-- main.tf
|-- versions.tf
|-- variable.tf
|-- terraform.tfvars.example
|-- backend.hcl.example
|-- output.tf
|-- eks/            # separate EKS stack
|-- keypair/
`-- modules/
    |-- cicd/         # ECR and the Control Node IAM role
    |-- networking/
    |-- security/
    |-- compute/
    |-- database/
    |-- monitoring/
    `-- observability/
```

## Requirements

- Terraform 1.5+
- AWS CLI configured with credentials
- An AWS account with permission to create VPC, EC2, RDS, NAT Gateway and security group resources
- An SSH public key at `keypair/key.pub`
- An existing private S3 bucket for Terraform state

## Configuration

Create your local configuration files from the templates:

```powershell
Copy-Item terraform.tfvars.example terraform.tfvars
Copy-Item backend.hcl.example backend.hcl
```

Edit `terraform.tfvars` before deployment. `control_node_cidr` controls SSH access to the Control Node. For an administrator workstation, use one public IP with a `/32` suffix, for example `203.0.113.10/32`.

### GitHub-hosted Actions SSH release access

The Terraform CI workflow in this repository validates configuration only. A separate release workflow may SSH from a GitHub-hosted runner to the Control Node and run a release script.

Keep administrator access in `control_node_cidr`. If that release workflow needs SSH, explicitly set `security.github_actions_ssh_cidrs` to the reviewed IPv4 ranges for GitHub Actions runners:

```hcl
security = {
  control_node_cidr = "ADMIN_PUBLIC_IP/32"
  github_actions_ssh_cidrs = [
    # Reviewed CIDRs from GitHub Meta API's `actions` list.
    "REPLACE_WITH_GITHUB_ACTIONS_CIDR",
  ]
}
```

Both values must be IPv4 CIDRs. Avoid `0.0.0.0/0`: the Control Node has administrator access to the cluster. The GitHub Actions list defaults to empty. GitHub-hosted runner addresses are shared and can change without notice; refresh the reviewed `actions` ranges before a release and whenever GitHub updates them. A stale allow-list will make the SSH release fail, while accepting all Internet addresses is not an acceptable workaround. Use a dedicated self-hosted runner or another fixed-egress deployment path when a stable source address is required.

After adding the reviewed CIDRs to the local `terraform.tfvars`, apply the approved Terraform change before enabling or running the release workflow. Until the Control Node security group has been updated in AWS, GitHub-hosted Actions cannot SSH to it. This Terraform repository does not run that workflow and does not contain Kubernetes application manifests.

Set a real RDS password in `database.password`. Keep `terraform.tfvars` local; it is ignored by Git.

Edit `backend.hcl` with the name of the existing S3 bucket used for remote Terraform state. Keep it local too; it is ignored by Git.

Configuration is grouped by responsibility in `terraform.tfvars`: `networking`, `security`, `compute`, `database`, `monitoring`, and `observability`. RDS sizing is controlled under `database`, while alert thresholds and Telegram delivery are controlled under `observability`.

### AWS account guard

Both stacks require `aws_account_id`. Terraform refuses to run when the active AWS profile belongs to another account.

### Telegram alert delivery

Set `observability.telegram_bot_token` and `observability.telegram_chat_id` in the ignored `terraform.tfvars` file. When both values are present, Terraform creates a Lambda subscription that forwards every message received by `dcjewelry-infrastructure-alerts` to that Telegram chat. The Lambda remains outside the VPC so it can reach the Telegram Bot API.

Do not commit the bot token. It is marked sensitive in Terraform output, but Terraform state still contains the Lambda environment variable; protect the remote state bucket and restrict its access.

Terraform creates alarms for CPU, memory, and root-disk usage on every provisioned EC2 host (Control Node and PMM), plus RDS CPU and free storage. Default thresholds are 80% CPU, 85% memory/disk, and 5 GiB free RDS storage; adjust them under `observability` in `terraform.tfvars`. Each alarm state change is forwarded as a readable Telegram notification.

## Deploy

Select the AWS profile first. It applies to both Terraform and the AWS CLI in this terminal:

```powershell
$env:AWS_PROFILE = "YOUR_PROFILE"
```

Foundation stack:

```powershell
terraform init -backend-config backend.hcl
terraform plan -out=tfplan
terraform apply tfplan
```

EKS stack, after the foundation is applied:

```powershell
cd eks
Copy-Item terraform.tfvars.example terraform.tfvars
Copy-Item backend.hcl.example backend.hcl
terraform init -backend-config backend.hcl
terraform plan -out=tfplan
terraform apply tfplan
```

Then, on the Control Node, run the command from `terraform output update_kubeconfig_command`. It requires the AWS CLI.

Traefik is not installed by Terraform. Install it with Helm as a `NodePort` Service using ports `30080` and `30443`; the load balancer is unhealthy until then.

### Destroy

Destroy only EKS to stop paying for the cluster, nodes, and load balancer:

```powershell
cd eks
terraform destroy
```

Delete PersistentVolumeClaims first, otherwise their EBS volumes remain. The ingress IP changes when the stack is recreated, so update the DuckDNS record.

Destroying the foundation stack **permanently deletes the database**, because RDS uses `skip_final_snapshot = true`.

## Pull request CI

Every push to `main` and every pull request targeting `main` checks formatting and validates both stacks. The workflow does not use AWS credentials, remote state, or `terraform apply`.

## Outputs

After applying, retrieve public IPs with:

```powershell
terraform output
```

The RDS instance is private and should be accessed only by the backend through its RDS endpoint.

## Test alert delivery

After `terraform apply`, confirm that Telegram forwarding was created:

```powershell
terraform output telegram_alerts_enabled
```

Publish a harmless SNS test message:

```powershell
$topicArn = terraform output -raw sns_alert_topic_arn
aws sns publish `
  --topic-arn $topicArn `
  --subject "DCJewelry test alert" `
  --message "Test: SNS -> Lambda -> Telegram is working."
```

To test the complete alarm path without generating load, temporarily set a CloudWatch alarm state:

```powershell
aws cloudwatch set-alarm-state `
  --alarm-name dcjewelry-control-node-cpu-high `
  --state-value ALARM `
  --state-reason "Manual Telegram delivery test. No infrastructure fault." `
  --region ap-southeast-1
```

CloudWatch returns the alarm to its real state after the next metric evaluation.

## PMM monitoring

PMM Server is deliberately private in `10.0.20.0/24`. It has no public IP; SSH administration is permitted only from Control Node, and HTTPS is permitted only from Control Node for the SSH tunnel. The PMM Client runs on this PMM bastion and connects privately to RDS on port `3306`.

### MySQL instance monitoring

The PMM MySQL Instance Summary shows database uptime, query throughput, buffer-pool activity, and connection health for the private DCJewelry RDS service.

![PMM MySQL instance summary for the DCJewelry RDS service](images/image.png)

### Query Analytics evidence

The screenshot below shows PMM Query Analytics collecting query digests from the private DCJewelry RDS instance.

![PMM Query Analytics showing DCJewelry application queries](images/image1.png)

The PMM service is named `dcjewelry-rds`; use the `dcjewelry` schema filter and a recent time range in **Query Analytics → Stored metrics** to focus on application traffic.

### CloudWatch to Telegram evidence

`image2` captures the final alert path: CloudWatch state changes are published to SNS, processed by Lambda, and delivered to Telegram in a readable format. The `ALARM` message shown is a manual delivery test; the following `OK` message confirms that CloudWatch returned to the real metric state.

![Telegram receives formatted DCJewelry ALARM and OK notifications](images/image2.png)

### 1. Deploy the monitoring infrastructure

The `monitoring` section in `terraform.tfvars` currently uses a `t3.small` instance with a 30 GiB encrypted root disk. This is a PMM lab baseline; it stores its data in a Docker volume and retains data for 14 days.

```powershell
terraform fmt -recursive
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

Retrieve the addresses needed below:

```powershell
terraform output control_node_public_ip
terraform output pmm_private_ip
terraform output rds_endpoint
```

### 2. Open the PMM UI securely through Control Node

Run this command from your Windows workstation and keep the terminal open. Replace the key path if yours differs.

```powershell
$controlNode = terraform output -raw control_node_public_ip
$pmmPrivateIp = terraform output -raw pmm_private_ip
ssh -i .\keypair\key -N -L "8443:${pmmPrivateIp}:443" "ubuntu@$controlNode"
```

Open `https://localhost:8443`. PMM uses a self-signed certificate initially, so the browser warning is expected. Sign in as `admin` / `admin`, then change that password immediately. No PMM dashboard port is exposed to the Internet.

### 3. Install and register PMM Client on the PMM bastion

First connect to the Control Node from the workstation. Then, from the Control Node, connect to the PMM private IP with the Terraform private key:

```powershell
$controlNode = terraform output -raw control_node_public_ip
ssh -i /home/ubuntu/.ssh/key ubuntu@PMM_PRIVATE_IP
```

On the PMM bastion, install PMM Client for Ubuntu/Debian:

```bash
wget https://repo.percona.com/apt/percona-release_latest.generic_all.deb
sudo dpkg -i percona-release_latest.generic_all.deb
sudo percona-release enable pmm3-client
sudo apt update
sudo apt install -y pmm-client
```

In the PMM UI, create a service-account token at **Users and access → Service accounts**. On the PMM bastion, register the PMM Client (use the PMM private IP, not a public address):

```bash
sudo pmm-admin config --server-insecure-tls \
  --server-url=https://service_token:REPLACE_WITH_GLSA_TOKEN@PMM_PRIVATE_IP:443 \
  PMM_PRIVATE_IP generic dcjewelry-pmm-bastion
```

Create a dedicated database account using an RDS master/admin connection. Choose and store a strong password outside Git:

```sql
CREATE USER 'pmm'@'%' IDENTIFIED BY 'REPLACE_WITH_A_STRONG_PASSWORD';
GRANT SELECT, PROCESS, REPLICATION CLIENT, RELOAD ON *.* TO 'pmm'@'%';
FLUSH PRIVILEGES;
```

Then, still on the PMM bastion, add RDS MySQL. Replace all placeholders with Terraform outputs and the PMM database password:

```bash
sudo pmm-admin add mysql \
  --username=pmm \
  --password='REPLACE_WITH_PMM_DB_PASSWORD' \
  --host=RDS_ENDPOINT \
  --port=3306 \
  --service-name=dcjewelry-rds \
  --query-source=perfschema

sudo pmm-admin status
```

### 4. Enable Query Analytics for RDS MySQL

The Terraform database parameter group enables `performance_schema=1`. RDS must be rebooted once after applying this pending-reboot setting. Then enable statement history with an RDS admin connection:

```sql
UPDATE performance_schema.setup_consumers
SET ENABLED = 'YES'
WHERE NAME = 'events_statements_history_long';
```

The DCJewelry Laravel backend uses PDO emulated prepares so RDS exposes application SQL text to PMM. Re-check the consumer after an RDS reboot because this runtime setting can reset.

For a production RDS connection, use the Amazon RDS CA bundle and add `--tls --tls-ca=/path/to/rds-ca-bundle.pem`; `--server-insecure-tls` is only for the PMM Server's initial self-signed certificate in this lab.

## Security notes

- Keep `keypair/key` and all database passwords private.
- `terraform.tfvars`, `backend.hcl`, and Terraform plan files are ignored by Git. Do not force-add them.
- SSH is permitted only from `control_node_cidr` and the optional reviewed `github_actions_ssh_cidrs` to the Control Node, then from the Control Node to the PMM Server. Terraform does not reject `0.0.0.0/0`, so use a `/32`.
- RDS port 3306 is restricted to the EKS node and PMM security groups.
- Use the encrypted S3 remote backend and state locking for all shared environments.
- The current NAT Gateway is in AZ 1 only. This is acceptable for a lab, but production should use one NAT Gateway per AZ.
- `skip_final_snapshot = true` is suitable for a lab only; change it before production so RDS has a final snapshot on deletion.
