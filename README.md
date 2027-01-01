# roboshop-infra-eks-dev

Copy of `roboshop-infra-dev` with a private EKS cluster added. This file lists what changed compared to `roboshop-infra-dev`.

EKS details (resources created, bastion setup, upgrade, rollback, destroy) are in [92-eks/README.md](92-eks/README.md).

## Changes

| Folder | Status | What changed |
|---|---|---|
| `00-vpc` | Changed | Load balancer tags on public and private subnets |
| `10-sg` | Changed | 2 new SGs: `eks_control_plane`, `eks_node` |
| `20-sg-rules` | Changed | 5 new ingress rules for EKS |
| `30-bastion` | Changed | Boot script also installs docker, kubectl, eksctl, kubens, k9s and helm, and gives `/var` the remaining disk |
| `40-databases` | Same code | State key only |
| `50-backend-alb` | Same code | State key only |
| `60-catalogue` | Same code | State key only |
| `70-acm` | Same code | State key only |
| `80-frontend-alb` | Same code | State key only |
| `90-components` | Same code | State key only |
| `91-cdn` | Same code | State key only |
| `92-eks` | **New** | EKS cluster, addons, blue/green node groups |
| `93-aws-lb-controller` | **New** | AWS Load Balancer Controller: IAM role, policy and helm release. State key `eks-aws-lb-controller.tfstate` |

### State keys (all folders)

Same S3 bucket, but every key starts with `eks`, so this repo never touches the state of `roboshop-infra-dev`. Example: `vpc.tfstate` is now `eks-vpc.tfstate`. `92-eks` uses `eks.tfstate`.

### 00-vpc

AWS Load Balancer Controller finds the subnets using these tags.

| Subnets | Tag |
|---|---|
| Public | `kubernetes.io/role/elb = "1"` |
| Private | `kubernetes.io/role/internal-elb = "1"` |

### 10-sg

`eks_control_plane` and `eks_node` are added at the **end** of `sg_names`. The list uses `count`, so adding in the middle recreates the existing SGs.

### 20-sg-rules

| Destination | Source | Port | Why |
|---|---|---|---|
| `eks_control_plane` | `bastion` | 443 | kubectl from bastion |
| `eks_control_plane` | `eks_node` | 443 | kubelet and pods to API server |
| `eks_node` | `eks_control_plane` | all | API server to kubelet and webhooks |
| `eks_node` | `eks_node` | all | Pod to pod across nodes |
| `eks_node` | `frontend_alb` | 80 | Frontend ALB to frontend pods |

### 92-eks

- EKS 1.36 with a private endpoint, using module `terraform-aws-modules/eks/aws` 21.31.0
- Bastion IAM role is the cluster admin
- Addons: `vpc-cni`, `eks-pod-identity-agent`, `kube-proxy`, `coredns`
- `blue` and `green` node groups for upgrades. Only blue is created by default

## Which folders to apply

For EKS: `00-vpc`, `10-sg`, `20-sg-rules`, `30-bastion`, `92-eks`. Then `93-aws-lb-controller` from bastion, if you need Ingress.

`50-backend-alb`, `60-catalogue`, `80-frontend-alb`, `90-components` and `91-cdn` are for running roboshop on EC2 instances. The EKS cluster does not need them.

## Before you apply

- **Do not run this and `roboshop-infra-dev` at the same time.** State is separate, but resource names, SSM parameters and DNS records are the same. Destroy one before creating the other.
- **Apply `20-sg-rules` only from your laptop.** It allows SSH from the IP that runs it, so applying from bastion locks your laptop out.
- **Pods cannot reach `40-databases` yet.** There are no rules from `eks_node` to the database SGs.
