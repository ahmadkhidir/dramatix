# Backend configuration for staging environment
bucket         = "dramatix-tfstate-staging"
key            = "terraform.tfstate"
region         = "eu-central-1"
dynamodb_table = "dramatix-tfstate-lock"
encrypt        = true
