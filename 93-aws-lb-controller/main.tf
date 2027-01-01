resource "helm_release" "controller" {
  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = var.controller_version
  namespace  = "kube-system"

  # region and vpcId are required, pods on these nodes cannot read the instance metadata
  # helm creates the ServiceAccount, the annotation gives it the IAM role
  values = [yamlencode({
    clusterName = local.common_name
    region      = "us-east-1"
    vpcId       = local.vpc_id
    serviceAccount = {
      create = true
      name   = local.service_account
      annotations = {
        "eks.amazonaws.com/role-arn" = aws_iam_role.controller.arn
      }
    }
  })]

  # permissions must exist before the controller starts, and until it is removed
  depends_on = [aws_iam_role_policy_attachment.controller]
}
