# EKS with blue/green node groups

Private EKS cluster `roboshop-dev`. We upgrade Kubernetes by creating the other colour node group with the new version, then removing the old colour.

## What this creates

**In `92-eks`** (23 resources in the first apply)

| Resource | Count | Purpose |
|---|---|---|
| EKS cluster `roboshop-dev` | 1 | Control plane 1.36, private endpoint only |
| Cluster IAM role + policy attachment | 1 + 1 | `AmazonEKSClusterPolicy`, lets the control plane manage AWS resources |
| CloudWatch log group | 1 | Control plane logs, `/aws/eks/roboshop-dev/cluster` |
| IAM OIDC provider | 1 | Lets pods use IAM roles through service accounts (IRSA) |
| Access entry + policy association | 1 + 1 | Makes the bastion IAM role cluster admin |
| Addons | 4 | `vpc-cni`, `eks-pod-identity-agent`, `kube-proxy`, `coredns` |
| Node group `roboshop-dev-blue` | 1 | 2 SPOT nodes (min 2, max 5), Amazon Linux 2023 |
| Launch template | 1 | Used by the blue nodes, attaches the `eks_node` SG |
| Node IAM role + policy attachments | 1 + 3 | Worker node, CNI and ECR read only policies |
| Tags on the SG that EKS creates | 3 | Project, Environment, Terraform |
| `time_sleep`, `null_resource` | 1 + 2 | Module helpers, nothing is created in AWS |

Green is not created by default. `enable_green = true` adds 6 resources: node group, launch template, node IAM role and 3 policy attachments.

EKS itself also creates a cluster security group, and the node group creates an Auto Scaling group with the EC2 instances. These are not in the Terraform state.

**In the other folders**

| Folder | Creates |
|---|---|
| `00-vpc` | VPC, public/private/database subnets, internet and NAT gateway, route tables. Subnets have the load balancer tags |
| `10-sg` | All roboshop SGs, plus `eks_control_plane` and `eks_node` |
| `20-sg-rules` | SG rules. For EKS: bastion and nodes to control plane on 443, control plane to nodes, node to node |
| `30-bastion` | Bastion EC2 instance with the EKS tools, and its IAM role |

> **Warning:** do not run this and `roboshop-infra-dev` at the same time. The state files are different (`eks-*.tfstate`), but the resource names and SSM parameters are the same. Destroy one before creating the other.

## 1. Create order

`00-vpc`, `10-sg`, `20-sg-rules`, `30-bastion`, `92-eks`

In each folder run `terraform init`, `terraform plan` and `terraform apply`.

> **Warning:** apply `20-sg-rules` only from your laptop. It allows SSH from the IP that runs it, so applying from bastion locks your laptop out.

## 2. Bastion setup

The API endpoint is private, so kubectl works only from bastion.

`30-bastion` installs docker, kubectl, eksctl, kubens, k9s and helm at first boot. It takes a few minutes. If something is missing, check `sudo cat /var/log/cloud-init-output.log`.

After the cluster is created, run this once on bastion:

```bash
aws eks update-kubeconfig --region us-east-1 --name roboshop-dev
kubectl get nodes -L nodegroup
```

kubectl 1.37 works with both 1.36 and 1.37 clusters.

## 3. AWS Load Balancer Controller

See [93-aws-lb-controller](../93-aws-lb-controller/README.md).

## 4. Upgrade 1.36 to 1.37

Change the values in `variables.tf`. Always read the plan before you type yes.

1. Check **Upgrade insights** in the EKS console, and PDBs with `kubectl get pdb -A`. A PDB with 0 allowed disruptions blocks the drain.
2. Control plane: `eks_version = "1.37"`, apply. Only the cluster and addons should change. The module also replaces its `time_sleep` and may update the OIDC provider thumbprint, that is normal. **If blue appears in the plan, stop.**
3. Green nodes: `enable_green = true` and `green_version = "1.37"`, apply. Wait until the green nodes are Ready.
   ```bash
   kubectl get nodes -l nodegroup=green
   ```
4. Move the pods. Cordon all blue nodes first, so pods do not move to another blue node.
   ```bash
   kubectl cordon -l nodegroup=blue
   kubectl drain -l nodegroup=blue --ignore-daemonsets --delete-emptydir-data
   ```
5. Test the application, then `enable_blue = false`, apply. Only blue should be destroyed.

For the next upgrade, do the same with the colours swapped.

## 5. Rollback

Possible only before removing blue (step 5). This moves the pods back to the old nodes. The control plane stays on 1.37.

```bash
kubectl uncordon -l nodegroup=blue
kubectl cordon -l nodegroup=green
kubectl drain -l nodegroup=green --ignore-daemonsets --delete-emptydir-data
```

## 6. Destroy

1. Delete Ingress, Gateway and LoadBalancer services first. Terraform does not know about the load balancers they created, and those block the VPC deletion.
2. If the AWS Load Balancer Controller is installed, destroy `93-aws-lb-controller` from bastion.
3. Destroy `92-eks`.
4. Then destroy the others in reverse order: `30-bastion`, `20-sg-rules`, `10-sg`, `00-vpc`.
