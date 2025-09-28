terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "5.99.1"
    }
  }
}





provider "aws" {
  region = var.region
  access_key = var.access_key
  secret_key = var.secret_key
}

resource "aws_vpc" "myvpc" {
  cidr_block = var.vpc_cidr
  tags = {
    Name="vpc1"
  }
}
resource "aws_subnet" "subnet1" {
  vpc_id = aws_vpc.myvpc.id
  cidr_block = var.public_subnet_cidr
  map_public_ip_on_launch = var.public_ip
  availability_zone = var.availability_zone
  tags = {
    Name="public_subnet"
  }
}
resource "aws_subnet" "subnet2" {
  vpc_id            = aws_vpc.myvpc.id
  cidr_block        = var.private_subnet_cidr
  availability_zone = var.availability_zone
  tags = {
    Name = "private_subnet"
  }
}
resource "aws_internet_gateway" "my_gateway" {
  vpc_id = aws_vpc.myvpc.id
  tags = {
    Name = "my_internetgateway"
  }
}
resource "aws_route_table" "my_route_table" {
  vpc_id = aws_vpc.myvpc.id
  tags = {
    Name = "my_route"
  }
}
resource "aws_route" "my_route" {
  route_table_id = aws_route_table.my_route_table.id
  destination_cidr_block = var.all_traffic
  gateway_id = aws_internet_gateway.my_gateway.id
}
resource "aws_route_table_association" "my_association" {
  route_table_id = aws_route_table.my_route_table.id
  subnet_id = aws_subnet.subnet1.id
}
resource "aws_security_group" "my_security" {
  name = var.security_group_name
  vpc_id = aws_vpc.myvpc.id
  ingress {
    from_port = var.port
    to_port = var.port
    protocol = var.protocol
    cidr_blocks = [var.all_traffic]
  }
  egress {
    from_port = var.port
    to_port = var.port
    protocol = var.protocol
    cidr_blocks = [var.all_traffic]
  }
  tags = {
    Name="my_security"
  }
}
resource "aws_instance" "my_instance" {
  ami = var.ami_id
  instance_type = var.instance_type
  key_name = var.key_pair
  subnet_id = aws_subnet.subnet1.id
  associate_public_ip_address = var.public_ip
  vpc_security_group_ids = [aws_security_group.my_security.id]
  user_data = <<-EOF
       #!/bin/bash
       apt-get update
       apt-get install -y tomcat10
       apt-get install -y apache2
       systemctl start apache2
       systemctl enable apache2
       EOF
  tags = {
    Name="server1"
  }
}
resource "aws_ami_from_instance" "tomcat-apache2" {
  name               = "tomcat-apache2"
  source_instance_id = aws_instance.my_instance.id
}
resource "aws_launch_template" "tomcat-apache2-template" {
  name = "tomcat-apache2-template"
  image_id = aws_ami_from_instance.tomcat-apache2.id
  instance_type = var.instance_type
  vpc_security_group_ids = [aws_security_group.my_security.id]
}
resource "aws_autoscaling_group" "mygroup" {
  max_size = 4
  min_size = 2
  desired_capacity = 2
  vpc_zone_identifier = [aws_subnet.subnet1.id]
  launch_template {
    id = aws_launch_template.tomcat-apache2-template.id
    version = "$Latest"
  }
}