terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
    }
  }
}

provider "aws" {
  region = "eu-west-2"
}

resource "aws_dynamodb_table" "notes" {
  name         = "notes-table"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }
}
# Zip up the Lambda code automatically
data "archive_file" "lambda_zip" {
  type        = "zip"
  source_file = "${path.module}/../lambda/notes_handler.py"
  output_path = "${path.module}/notes_handler.zip"
}

# IAM role that Lambda will "assume" (act as) when it runs
resource "aws_iam_role" "lambda_role" {
  name = "notes-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "lambda.amazonaws.com"
      }
    }]
  })
}

# Attach AWS's managed policy for basic Lambda logging (CloudWatch Logs)
resource "aws_iam_role_policy_attachment" "lambda_logs" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# Custom policy: allow Lambda to read/write the notes DynamoDB table
resource "aws_iam_role_policy" "lambda_dynamodb" {
  name = "notes-lambda-dynamodb-policy"
  role = aws_iam_role.lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "dynamodb:PutItem",
        "dynamodb:GetItem",
        "dynamodb:UpdateItem",
        "dynamodb:DeleteItem",
        "dynamodb:Scan"
      ]
      Resource = aws_dynamodb_table.notes.arn
    }]
  })
}

# The Lambda function itself
resource "aws_lambda_function" "notes_handler" {
  function_name    = "notes-handler"
  filename         = data.archive_file.lambda_zip.output_path
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256
  handler          = "notes_handler.lambda_handler"
  runtime          = "python3.12"
  role             = aws_iam_role.lambda_role.arn
  timeout          = 10
}
# API Gateway - HTTP API (simpler & cheaper than REST API)
resource "aws_apigatewayv2_api" "notes_api" {
  name          = "notes-api"
  protocol_type = "HTTP"
}

# Connects API Gateway to your Lambda function
resource "aws_apigatewayv2_integration" "lambda_integration" {
  api_id                 = aws_apigatewayv2_api.notes_api.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.notes_handler.invoke_arn
  integration_method     = "POST"
  payload_format_version = "2.0"
}

# Route: POST /notes (create)
resource "aws_apigatewayv2_route" "create_note" {
  api_id    = aws_apigatewayv2_api.notes_api.id
  route_key = "POST /notes"
  target    = "integrations/${aws_apigatewayv2_integration.lambda_integration.id}"
}

# Route: GET /notes (list all)
resource "aws_apigatewayv2_route" "list_notes" {
  api_id    = aws_apigatewayv2_api.notes_api.id
  route_key = "GET /notes"
  target    = "integrations/${aws_apigatewayv2_integration.lambda_integration.id}"
}

# Route: GET /notes/{id} (get one)
resource "aws_apigatewayv2_route" "get_note" {
  api_id    = aws_apigatewayv2_api.notes_api.id
  route_key = "GET /notes/{id}"
  target    = "integrations/${aws_apigatewayv2_integration.lambda_integration.id}"
}

# Route: PUT /notes/{id} (update)
resource "aws_apigatewayv2_route" "update_note" {
  api_id    = aws_apigatewayv2_api.notes_api.id
  route_key = "PUT /notes/{id}"
  target    = "integrations/${aws_apigatewayv2_integration.lambda_integration.id}"
}

# Route: DELETE /notes/{id} (delete)
resource "aws_apigatewayv2_route" "delete_note" {
  api_id    = aws_apigatewayv2_api.notes_api.id
  route_key = "DELETE /notes/{id}"
  target    = "integrations/${aws_apigatewayv2_integration.lambda_integration.id}"
}

# Deployment stage - makes the API publicly accessible
resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.notes_api.id
  name        = "$default"
  auto_deploy = true
}

# Grants API Gateway permission to invoke your Lambda function
resource "aws_lambda_permission" "api_gateway" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.notes_handler.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.notes_api.execution_arn}/*/*"
}

# Print the API URL after deployment
output "api_url" {
  value = aws_apigatewayv2_stage.default.invoke_url
}