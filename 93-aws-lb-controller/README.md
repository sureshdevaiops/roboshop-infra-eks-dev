# AWS Load Balancer Controller

Creates an ALB for every Ingress in the `roboshop-dev` cluster.

## What this creates

| Resource | Purpose |
|---|---|
| IAM policy `roboshop-dev-aws-lb-controller` | Permissions to create and manage load balancers |
| IAM role `roboshop-dev-aws-lb-controller` | Has the policy, only the controller's ServiceAccount can use it |
| Policy attachment | Connects the two |
| Helm release `aws-load-balancer-controller` | Controller v3.8.0 in `kube-system`, and its ServiceAccount |

The OIDC provider is not here, `92-eks` already created it.

```
Controller pod -> ServiceAccount -> IAM role -> IAM policy
                                       |
                                 trusts OIDC provider
```

## Create

Run it on **bastion**, not on your laptop. Helm connects to the cluster endpoint, and that is private. `92-eks` must be applied and the nodes must be Ready.

From your laptop, in `roboshop-infra-eks-dev`:

```bash
ssh ec2-user@<bastion-public-ip> mkdir -p 93-aws-lb-controller
scp 93-aws-lb-controller/*.tf 93-aws-lb-controller/iam-policy.json ec2-user@<bastion-public-ip>:93-aws-lb-controller/
```

On bastion:

```bash
cd 93-aws-lb-controller
terraform init
terraform plan
terraform apply
```

To use Gateway API, install its CRDs before this. The controller looks for them only when it starts.

## Check

```bash
aws eks update-kubeconfig --region us-east-1 --name roboshop-dev
kubectl -n kube-system get deploy aws-load-balancer-controller     # READY 2/2
kubectl -n kube-system get sa aws-load-balancer-controller -o yaml | grep role-arn
kubectl -n kube-system logs -l app.kubernetes.io/name=aws-load-balancer-controller --tail=30
kubectl get ingressclass                                           # alb
```

| Problem | Reason |
|---|---|
| `i/o timeout` in plan or apply | You are not on bastion |
| Error reading the OIDC provider | `92-eks` apply is not finished |
| `AccessDenied` in the logs | ServiceAccount has no role ARN, or `iam-policy.json` is from another version |
| Ingress has no ADDRESS | Run `kubectl describe ingress <name>`, the events show the reason |

## Destroy

Do this before destroying `92-eks`.

1. Delete all Ingress and Gateway resources and wait for the ALBs to go. The controller is what deletes them.
2. Run `terraform destroy` here, on bastion.
