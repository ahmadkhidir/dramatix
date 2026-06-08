# Backend configuration for production environment
bucket         = "dramatix-tfstate-prod"
key            = "terraform.tfstate"
region         = "eu-central-1"
dynamodb_table = "dramatix-tfstate-lock"
encrypt        = true
