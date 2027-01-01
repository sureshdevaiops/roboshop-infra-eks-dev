# Only this ServiceAccount of this cluster can use the role
resource "aws_iam_role" "controller" {
  name = local.common_tags.Name # roboshop-dev-aws-lb-controller

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRoleWithWebIdentity"
        Effect = "Allow"
        Principal = {
          Federated = local.oidc_provider_arn
        }
        Condition = {
          StringEquals = {
            "${local.oidc_issuer}:aud" = "sts.amazonaws.com"
            "${local.oidc_issuer}:sub" = "system:serviceaccount:kube-system:${local.service_account}"
          }
        }
      },
    ]
  })

  tags = local.common_tags
}

# https://github.com/kubernetes-sigs/aws-load-balancer-controller/blob/v3.8.0/docs/install/iam_policy.json
resource "aws_iam_policy" "controller" {
  name   = local.common_tags.Name
  policy = file("${path.module}/iam-policy.json")

  tags = local.common_tags
}

resource "aws_iam_role_policy_attachment" "controller" {
  role       = aws_iam_role.controller.name
  policy_arn = aws_iam_policy.controller.arn
}
