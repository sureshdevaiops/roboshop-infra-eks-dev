data "aws_eks_cluster" "main" {
  name = local.common_name
}

data "aws_eks_cluster_auth" "main" {
  name = local.common_name
}

# created by 92-eks
data "aws_iam_openid_connect_provider" "main" {
  url = data.aws_eks_cluster.main.identity[0].oidc[0].issuer
}
