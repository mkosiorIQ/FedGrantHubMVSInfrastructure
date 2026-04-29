resource "aws_iam_role" "hello_ssm" {
  name               = "hello-app-ssm-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "hello_ssm" {
  role       = aws_iam_role.hello_ssm.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "hello_ssm" {
  name = "hello-app-ssm-profile"
  role = aws_iam_role.hello_ssm.name
}

resource "aws_instance" "hello" {
  ami                         = var.ami_id
  instance_type               = "t3.micro"
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [var.security_group_id]
  associate_public_ip_address = true
  iam_instance_profile        = aws_iam_instance_profile.hello_ssm.name

  user_data = <<-EOF
    #!/bin/bash
    amazon-linux-extras install nginx1 -y
    systemctl enable nginx
    systemctl start nginx
    echo "Hello World" > /usr/share/nginx/html/index.html
  EOF

  tags = {
    Name = "hello-world-instance"
  }
}

output "public_ip" {
  value = aws_instance.hello.public_ip
}
