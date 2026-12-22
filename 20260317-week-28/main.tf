
resource "aws_instance" "jenkins" {
  ami           = "ami-0150ccaf51ab55a51" # Replace with a valid AMI ID for your region
  instance_type = "t2.medium"                 #Replace with your desired instance type
  subnet_id     = aws_subnet.public-us-east-1a.id
  key_name      = "Jenkins-Server" # Replace with your key pair name (mine was created manually in AWS)
  tags = {
    Name = "Jenkins Instance"
  }

  vpc_security_group_ids      = [aws_security_group.jenkins_sg.id]
  associate_public_ip_address = true

  # User data script to install Docker and run Jenkins
  # This script will be executed on instance creation
  # It updates the system, installs Docker, and runs Jenkins in a container
  # Make sure to adjust the script as needed for your specific requirements
  user_data = <<-EOF
    #!/bin/bash
    dnf update -y
    dnf install -y docker git curl unzip
    systemctl enable --now docker
    usermod -aG docker ec2-user

    docker run -d \
      --name jenkins \
      -p 8080:8080 \
      -v /var/run/docker.sock:/var/run/docker.sock \
      -v jenkins_home:/var/jenkins_home \
      --user root \
      jenkins/jenkins:lts
  EOF
}

resource "aws_s3_bucket" "frontend" {
  bucket_prefix = "jenkins-bucket-"
  force_destroy = true
  tags = {
    Name = "Jenkins Bucket"
  }
}

  
