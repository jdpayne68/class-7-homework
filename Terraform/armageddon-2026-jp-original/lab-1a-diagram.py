#ec2 --> rds integration diagram
from diagrams import Diagram
from diagrams.aws.network import VPC
from diagrams.aws.compute import EC2
from diagrams.aws.database.RDS import RDSMySQLInstance
from diagrams.aws.security import SecretsManager
from diagrams.aws.general import user  



with Diagram("EC2 Web App --> RD (MySQL) Notes App", show=False):
    with VPC("VPC"):
        ec2 = EC2("lab-ec2-app")
        rds = RDSMySQLInstance("lab-mysql")
        security = SecretsManager("sg-rec2-lab")
        


#lab-mysql, sg-rds-lab