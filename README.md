# Serverless Notes API (AWS)

A fully serverless REST API for creating, reading, updating, and deleting notes, built on AWS using Terraform (Infrastructure as Code).

This project was built as a hands-on portfolio piece to demonstrate practical experience with serverless architecture on AWS, complementing static site hosting and three-tier VM-based projects built on Azure.

## Architecture

```
Client (curl / Postman)
        │
        ▼
  API Gateway (HTTP API)
        │
        ▼
   AWS Lambda (Python 3.12)
        │
        ▼
   DynamoDB (notes-table)
```

- **API Gateway (HTTP API)** - receives HTTP requests and routes them to Lambda based on method + path
- **AWS Lambda** - a single Python function handling all CRUD operations, routed internally by HTTP method
- **DynamoDB** - a NoSQL table storing notes, using on-demand (pay-per-request) billing
- **IAM** - a dedicated least-privilege role grants Lambda only the specific DynamoDB actions it needs (PutItem, GetItem, UpdateItem, DeleteItem, Scan) no broader permissions
- **Terraform** - the entire stack (DynamoDB, IAM role/policy, Lambda, API Gateway routes) is defined as code and deployed with `terraform apply`

## Why these choices

- **HTTP API over REST API**: cheaper and simpler for a small project like this, while still supporting the routing features needed
- **PAY_PER_REQUEST billing on DynamoDB**: no fixed hourly cost, scales to zero when idle, ideal for a free-tier portfolio project
- **Single Lambda function**: keeps the project simple and cheap to run (one function to manage) while still cleanly separating each operation into its own Python function internally

## API Endpoints

| Method | Path           | Description        |
|--------|----------------|---------------------|
| POST   | /notes         | Create a new note   |
| GET    | /notes         | List all notes      |
| GET    | /notes/{id}    | Get a single note   |
| PUT    | /notes/{id}    | Update a note       |
| DELETE | /notes/{id}    | Delete a note       |

## Example usage

```bash
# Create a note
curl -X POST https://<api-url>/notes \
  -H "Content-Type: application/json" \
  -d '{"title":"My first note","content":"Hello from AWS"}'

# List all notes
curl https://<api-url>/notes

# Get one note
curl https://<api-url>/notes/{id}

# Update a note
curl -X PUT https://<api-url>/notes/{id} \
  -H "Content-Type: application/json" \
  -d '{"title":"Updated","content":"Edited content"}'

# Delete a note
curl -X DELETE https://<api-url>/notes/{id}
```

## Project structure

```
aws-notes-api/
├── terraform/          # Infrastructure as Code (DynamoDB, Lambda, API Gateway, IAM)
│   └── main.tf
├── lambda/              # Python Lambda function code
│   └── notes_handler.py
└── README.md
```

## Deployment

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

Terraform will output the live API URL after a successful apply.

## Skills demonstrated

- Serverless architecture design (API Gateway + Lambda + DynamoDB)
- Infrastructure as Code with Terraform
- IAM least-privilege role/policy design
- Python (boto3) for AWS SDK integration
- REST API design and testing (curl)
- Debugging via AWS CloudWatch Logs
