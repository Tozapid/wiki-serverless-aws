resource "aws_cloudwatch_log_group" "lambda" {
  #checkov:skip=CKV_AWS_158: "Ensure that CloudWatch Log Group is encrypted by KMS"
  #checkov:skip=CKV_AWS_338:Thirty days is enough for this private app and keeps the log bill small.
  name              = "/aws/lambda/${local.name}-api"
  retention_in_days = 30
}

data "archive_file" "api" {
  type        = "zip"
  source_file = "${path.module}/lambda/lambda_app.py"
  output_path = "${path.root}/.build/${local.name}-lambda_app.zip"
}

resource "aws_lambda_function" "api" {
  #checkov:skip=CKV_AWS_50:X-Ray is disabled to avoid extra cost on a low-traffic app.
  #checkov:skip=CKV_AWS_115:Reserved concurrency is left to the account pool.
  #checkov:skip=CKV_AWS_116:This function is synchronous. Failures are returned to the caller.
  #checkov:skip=CKV_AWS_117:The function only calls public AWS endpoints for DynamoDB, S3 and SSM.
  #checkov:skip=CKV_AWS_173:Environment values are resource names, not secrets.
  #checkov:skip=CKV_AWS_272:Code signing is not used for this internal function.
  function_name = "${local.name}-api"
  role          = aws_iam_role.lambda.arn
  runtime       = local.python_runtime
  architectures = ["arm64"]
  handler       = "lambda_app.handler"
  memory_size   = 256
  timeout       = 20

  filename         = data.archive_file.api.output_path
  source_code_hash = data.archive_file.api.output_base64sha256

  environment {
    variables = {
      PYTHON_LAZY_IMPORTS = local.python_lazy_imports
      # The demo only: what arm_reset needs to start the timer of the reset.
      RESET_SCHEDULE_NAME      = local.reset ? local.reset_schedule_name : ""
      RESET_DELAY_HOURS        = tostring(var.reset_delay_hours)
      RESET_FUNCTION_ARN       = local.reset ? local.reset_function_arn : ""
      RESET_ROLE_ARN           = local.reset ? local.reset_scheduler_role_arn : ""
      VERSION                  = local.version
      RELEASES_REPOSITORY      = var.releases_repository
      TABLE_NAME               = aws_dynamodb_table.tiddlers.name
      FILES_BUCKET             = aws_s3_bucket.files.id
      FILE_MAX_BYTES           = tostring(var.file_max_bytes)
      CLOUDFRONT_KEY_PAIR_ID   = local.files_key.public_key_id
      FILES_KEY_PARAMETER_NAME = local.files_key.private_key_parameter
      USER_POOL_ID             = aws_cognito_user_pool.main.id
      ADMIN_GROUP              = aws_cognito_user_group.admins.name
      INVITE_EMAILS            = var.invite_emails && !var.demo ? "true" : "false"
    }
  }

  logging_config {
    log_format = "Text"
    log_group  = aws_cloudwatch_log_group.lambda.name
  }

  depends_on = [aws_iam_role_policy.lambda]
}
