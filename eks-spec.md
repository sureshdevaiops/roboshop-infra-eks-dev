# Spec: EKS cluster with blue/green node groups

Repo: `C:\devops\daws-92s\repos\roboshop-infra-dev`

## Goal

Create a private EKS cluster with Terraform in the existing roboshop VPC. Kubernetes upgrades are done with blue/green managed node groups: upgrade control plane, create the other colour with the new version, drain the old colour, remove it.

## Rules

- Follow the existing structure and style: one folder per layer, same file names (`provider.tf`, `data.tf`, `locals.tf`, `variables.tf`, `main.tf`), values shared through SSM parameters, `project`/`environment` variables, same comment style. This code is used for teaching, so keep it simple.
- Same AWS provider version (6.70.0) and same S3 backend bucket. State key: `eks.tfstate`.
- Do not run `terraform apply` or `destroy`. Do not commit or push.
- `30-bastion/locals.tf` has uncommitted local changes. Do not touch or revert them.

## Changes in existing folders

**00-vpc:** pass subnet tags to the VPC module, so AWS Load Balancer Controller can find the subnets.
- `public_subnet_tags`: `kubernetes.io/role/elb = "1"`
- `private_subnet_tags`: `kubernetes.io/role/internal-elb = "1"`

**10-sg:** add `eks_control_plane` and `eks_node` at the **end** of `sg_names`. The list uses `count`, so adding in the middle recreates existing SGs.

**20-sg-rules:** add data sources, locals and these ingress rules.

| Destination | Source | Port |
|---|---|---|
| eks_control_plane | bastion | 443 tcp |
| eks_control_plane | eks_node | 443 tcp |
| eks_node | eks_control_plane | all (`ip_protocol = "-1"`, no ports) |
| eks_node | eks_node | all (`ip_protocol = "-1"`, no ports) |

## New folder: 92-eks

Use module `terraform-aws-modules/eks/aws`, version `21.31.0`.

**Cluster**
- Name `roboshop-dev` (`${project}-${environment}`), private subnets.
- Private endpoint enabled, public endpoint disabled.
- Use the SGs from SSM: `create_security_group = false`, `create_node_security_group = false`, and pass both SG IDs.
- No customer KMS key: `create_kms_key = false`, `encryption_config = null`.
- Access entry giving the bastion IAM role `AmazonEKSClusterAdminPolicy` at cluster scope. Read the role with `data "aws_iam_role"`. It is expected to be `roboshop-dev-bastion`; confirm the name from `30-bastion`, including its local changes.
- Do not set `enable_cluster_creator_admin_permissions`. If terraform is applied from bastion, it duplicates the access entry above.

**Addons**
- `vpc-cni` and `eks-pod-identity-agent` with `before_compute = true`, plus `kube-proxy` and `coredns`.
- `most_recent = false` for all, so addon versions follow the control plane version.

**Variables**

| Variable | Default |
|---|---|
| `eks_version` | `"1.36"` |
| `enable_blue` / `blue_version` | `true` / `"1.36"` |
| `enable_green` / `green_version` | `false` / `"1.36"` |
| `node_instance_types` | `["t3.large", "t3a.large", "m5.large", "m6i.large"]` |
| `node_capacity_type` | `"SPOT"` |
| `node_min_size` / `node_max_size` / `node_desired_size` | `2` / `5` / `2` |

**Node groups:** `blue` and `green` in `eks_managed_node_groups`, identical except colour and version.
- `create = var.enable_<colour>`
- `kubernetes_version = var.<colour>_version`. Each colour has its own version, so a control plane upgrade does not touch the nodes.
- `use_latest_ami_release_version = false`. Default is `true`, which replaces nodes on any apply after AWS releases a new AMI.
- `ami_type = "AL2023_x86_64_STANDARD"`
- Name `roboshop-dev-<colour>`, label `nodegroup = "<colour>"` for cordon and drain.

**Outputs:** cluster name, cluster version, and the `aws eks update-kubeconfig` command.

## README.md in 92-eks

Keep it short and cover:

1. **Create order:** `00-vpc`, `10-sg`, `20-sg-rules`, `30-bastion`, `92-eks`. Warn that `20-sg-rules` must be applied only from the laptop: it allows SSH from the IP that runs it, so applying from bastion locks the laptop out.
2. **Bastion setup:** install kubectl 1.37 and run `update-kubeconfig`. kubectl works only from bastion.
3. **Upgrade 1.36 to 1.37:**
   1. Check Upgrade insights and PDBs.
   2. `eks_version = "1.37"`, apply. If blue appears in the plan, stop.
   3. `enable_green = true`, `green_version = "1.37"`, apply. Wait for Ready nodes.
   4. `kubectl cordon -l nodegroup=blue`, then `kubectl drain -l nodegroup=blue --ignore-daemonsets --delete-emptydir-data`. Cordon all blue nodes first, so pods do not move to another blue node.
   5. Test the application, then `enable_blue = false`, apply.
4. **Rollback:** before removing blue, uncordon blue and drain green.
5. **Destroy:** delete Ingress, Gateway and LoadBalancer services first, then `92-eks` before the SG and VPC folders.

## Acceptance checks

- `terraform fmt` is not required, because existing code does not follow it. `terraform init -backend=false` and `terraform validate` pass in all four changed folders.
- If AWS credentials are available, run `terraform plan` only:
  - `00-vpc`: tag updates in place, nothing replaced.
  - `10-sg`: only additions, existing SGs not changed.
- `92-eks` can be planned only after `10-sg` is applied. Expected plans:

| Step | Expected |
|---|---|
| Create | blue created, no green node group |
| `eks_version = "1.37"` | cluster and addons change, **nothing under blue** |
| Enable green | only green resources added |
| Disable blue | only blue resources destroyed |

## Out of scope

AWS Load Balancer Controller, Argo CD, ingress ALB SG, and rules from `eks_node` to the `40-databases` instances.