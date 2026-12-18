# Cost estimate

Region us-east-1, on-demand prices (December 2026, from the AWS Pricing Calculator), one month of
730 hours with everything running.

| Service | Quantity | Unit price | Per month |
|---|---|---|---|
| EC2 t3.medium (k3s server, k3s agent, database) | 3 x 730 h | 0.0416 USD/h | 91.1 USD |
| EBS gp3, 30 GB each | 90 GB | 0.08 USD/GB | 7.2 USD |
| Public IPv4 address (the server's Elastic IP) | 730 h | 0.005 USD/h | 3.7 USD |
| Secrets Manager | 3 secrets | 0.40 USD each | 1.2 USD |
| CloudWatch Logs, 7 days retention | below 1 GB | 0.50 USD/GB | 0.5 USD |
| ECR, S3 (backups, files), SSM, data transfer | a few hundred MB | | below 1 USD |
| **Total** | | | **about 104 USD** |

Per day: about 3.5 USD. The Learner Lab credit is 50 USD, so the platform can run for about
two weeks; the project used it for a few days and destroys it at the end.

What keeps it cheap:

- No NAT Gateway (33 USD per month): the k3s server does NAT for the private subnet (ADR 0007).
- No load balancer and no managed database: Traefik on the server, PostgreSQL on a VM.
- Private subnet traffic to S3 goes through a free gateway endpoint.
- Logs are kept 7 days, backups 30 days, Prometheus 3 days.

Calculator link: https://calculator.aws/#/estimate?id=5b4b6a665e45b404058dd10b4667cfc7a5d05c15
