output "cluster_name" { value = module.eks.cluster_name }
output "cluster_endpoint" { value = module.eks.cluster_endpoint }
output "ecr_repository" { value = aws_ecr_repository.services.repository_url }
output "external_secrets_role_arn" { value = aws_iam_role.external_secrets.arn }
output "loki_chunks_bucket" { value = aws_s3_bucket.loki["chunks"].bucket }
output "loki_ruler_bucket" { value = aws_s3_bucket.loki["ruler"].bucket }
output "loki_admin_bucket" { value = aws_s3_bucket.loki["admin"].bucket }
output "loki_role_arn" { value = aws_iam_role.loki.arn }
