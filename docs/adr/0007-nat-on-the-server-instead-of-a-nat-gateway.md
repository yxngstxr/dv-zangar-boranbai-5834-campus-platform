# 0007. NAT on the k3s server instead of a NAT Gateway

## Status
Accepted

## Context
The agent and the database VM are in a private subnet with no public address, but they must
reach the internet and AWS APIs to install packages, pull images from ECR, read Secrets Manager
and send logs. A NAT Gateway costs about 33 USD per month plus traffic, which is a large part of
a 50 USD lab budget.

## Decision
The k3s server (public subnet, Elastic IP) forwards traffic for the private subnet:
`source_dest_check` is off on its network interface, the private route table sends `0.0.0.0/0`
to that interface, and a systemd unit (`nat-rules.service`) enables IP forwarding and masquerades
outgoing packets. The server's security group allows only HTTPS (443) from the private subnet.
Traffic to S3 does not use the NAT: a free gateway endpoint carries it.

## Alternatives
- NAT Gateway: managed and highly available, but about 33 USD per month.
- Public IPs on every VM: simple, but the database would no longer be private.
- VPC endpoints for every service: each interface endpoint also costs money.

## Consequences
The server is a single point of failure for outbound traffic of the private nodes (the app
keeps serving users, it only loses outbound access). Only port 443 is forwarded, so packages
and images must come over HTTPS. For production a NAT Gateway per availability zone is the
right choice.
