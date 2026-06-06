# Backend configuration for dev environment
bucket         = "dramatix-tfstate-dev"
key            = "terraform.tfstate"
region         = "eu-central-1"
dynamodb_table = "dramatix-tfstate-lock"
encrypt        = true
