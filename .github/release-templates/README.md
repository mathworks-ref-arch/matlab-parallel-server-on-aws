# MATLAB Parallel Server {{ CURRENT_RELEASE }} on Amazon Web Services (Linux VM)

## Step 1. Deploy the Template

Click the **Launch Stack** button for your desired region below to deploy the cloud resources on Amazon&reg; Web Services (AWS&reg;). This opens the AWS console in your web browser.

| Region | Launch Link |
| --------------- | ----------- |
{% for region in regions -%}
| **{{ region }}** | [![alt text](https://s3.amazonaws.com/cloudformation-examples/cloudformation-launch-stack.png "Start a cluster using the template")](https://{{ region }}.console.aws.amazon.com/cloudformation/home?region={{ region }}#/stacks/create/review?templateURL={{ template_url }}) |
{% endfor %}

To deploy the cluster in a region not listed above, see [Deploy Cluster in a Custom Region](#deploy-cluster-in-a-custom-region).

## Step 2. Configure the Cloud Resources
Clicking the **Launch Stack** button above opens the “Quick create stack” page in your browser. You can configure the parameters on this page. It is easier to complete the steps if you position these instructions and the AWS console window side by side.

1. Specify a stack name in the AWS CloudFormation console. The name must be unique within your AWS account.

2. Specify and check the defaults for these resource parameters:

| Parameter label | Description |
| --------------- | ----------- |
{% for parameter in parameters -%}
| **{{ parameter.label }}** | {{ parameter.description }} |
{% endfor %}

3. Tick the box to accept that the template uses Identity and Access Management (IAM) roles. These roles allow:
    * The instances to transfer the shared secret information between the nodes, via the Amazon S3&trade; bucket, to establish SSL encrypted communications.
    * The instances to write the cluster profile to the S3 bucket for secure access to the cluster from the client MATLAB&reg;.
    * A custom lambda function to delete the contents of this S3 bucket when you delete the stack.

4. Tick the box to accept that the template will auto expand [nested stacks](#nested-stacks).

5. Click the **Create** button.

When you click **Create**, the cluster is created using AWS CloudFormation templates.

## Step 3: Connect to Your Cluster From MATLAB

1. After clicking **Create stack**, you are taken to the **Stack details** page for your Stack. Wait for the Status to reach **CREATE\_COMPLETE**. This may take up to 10 minutes.
2. Select **Outputs**.

    ![Stack Outputs On Completion](../../img/cloudformation-stack-creation-complete.png)

3. Click the link next to **BucketURL** under **Value**.
4. Select the profile (**ClusterName.mlsettings**) and click **Download**.
5. Open MATLAB.
6. In the Parallel drop-down menu in the MATLAB toolstrip, select **Create and Manage Clusters**.
7. Click **Import**.
8. Select the downloaded profile, and click **Open**.
9. Click **Set as Default**.
10. (Optional) Validate your cluster by clicking the **Validate** button.

After setting the cloud cluster as default, the next time you run a parallel language command (such as `parfor`, `spmd`, `parfeval` or `batch`), MATLAB connects to the cluster. The first time you connect, you are prompted for your MathWorks&reg; account login. The first time you run a task on a worker, it takes several minutes for the worker MATLAB to start. This delay is due to initial loading of data from the EBS volumes. This is a one-time operation, and subsequent tasks begin much faster.

Your cluster is now ready to use. 

**NOTE**: Use the profile and client IP address range to control access to your cloud resources. Anyone with the profile file can connect to your resources from a machine within the specified IP address range and run jobs on it.

Your cluster remains running after you close MATLAB. To delete your cluster, follow these instructions.

## Delete Your Cloud Resources

You can remove the CloudFormation stack and all associated resources when you are done with them. Note that you cannot recover resources once they are deleted. After you delete the cloud resources, you cannot use the downloaded profile again.

1. Select your stack in the CloudFormation Stacks screen. Select **Delete**.

     ![CloudFormation Stacks Delete](../../img/cloudformation-delete-stack.png)

2. Confirm the delete when prompted. CloudFormation then deletes your resources within a few minutes.

# Additional Information

## Configure Private Network

To deploy a MATLAB Parallel Server cluster without Public IPv4 addresses for the headnode and the worker nodes, set the `ClusterCommunicationMode` parameter to either `PrivateIP` or `PrivateDNS`. Ensure to meet these requirements before deploying the cluster in a private network configuration.

### Enable Access for Client Machines

Specify the private IPv4 addresses of the clients that can access or submit jobs to the cluster using the `ClientIPAddress` parameter. This field accepts a comma-separated list of IPv4 addresses, for example, `10.0.1.0/24,10.0.2.50`. Note that the client machines must be in the same or peered network as the cluster.

### Enable Outbound Internet Access

Ensure that the headnode and worker nodes have outbound internet access for:
- Online licensing: Access to `*.mathworks.com`, if you use online licensing for MATLAB Parallel Server.
- [Autoscaling](#use-autoscaling) and [auto-termination](#automatically-terminate-the-matlab-parallel-server-cluster): Access to Amazon EC2 and Autoscaling services for cluster scaling and termination operations.
- S3 bucket access: Access to the cluster S3 bucket for transferring cluster profile and other files.
- Stack deployment: Access to the CloudFormation service to send stack events. Without this access, the headnode remains in the `CREATE_IN_PROGRESS` state during stack deployment.
- CloudWatch Logs: Access to CloudWatch Logs to deliver logs for monitoring and troubleshooting.
- SSM management: Access to AWS Systems Manager for instance management. This access is needed if you set the `SnapshotOnStackDeletion` parameter to `Yes`.

If you use a NAT Gateway in the VPC, these requirements are automatically satisfied. Otherwise, you must configure VPC endpoints for required services. To easily create a VPC with these settings, use the [VPC CloudFormation Template](https://github.com/mathworks-ref-arch/iac-building-blocks/tree/main/aws/vpc-template/v1/README.md).

| Endpoint Service | Type | Purpose |
|-----------------|------|---------|
| `com.amazonaws.region.ec2` | Interface | EC2 instance management |
| `com.amazonaws.region.autoscaling` | Interface | Auto Scaling group operations |
| `com.amazonaws.region.cloudformation` | Interface | CloudFormation stack operations |
| `com.amazonaws.region.logs` | Interface | CloudWatch logging |
| `com.amazonaws.region.s3` | Gateway | S3 bucket access for cluster configuration |

If you set `SnapshotOnStackDeletion` to `Yes`, you must configure these additional VPC endpoints.

| Endpoint Service | Type | Purpose |
|-----------------|------|---------|
| `com.amazonaws.region.ssm` | Interface | Systems Manager operations |
| `com.amazonaws.region.ssmmessages` | Interface | Systems Manager messaging |
| `com.amazonaws.region.ec2messages` | Interface | EC2 Systems Manager messaging |

For details on creating VPC endpoints, see the AWS documentation on [Creating a VPC Endpoint](https://docs.aws.amazon.com/vpc/latest/privatelink/create-interface-endpoint.html#create-interface-endpoint-aws).

> Note: You must enable private DNS names for interface endpoints to ensure that requests that use the public AWS service endpoints resolve to your VPC endpoint. For details, see the AWS documentation on [Enable private DNS names](https://docs.aws.amazon.com/vpc/latest/privatelink/interface-endpoints.html#enable-private-dns-names).


### Set Cluster Communication Mode

The `ClusterCommunicationMode` parameter specifies how the cluster nodes (headnode and workers) identify themselves to the client and to each other.

- `PublicDNS` (default): All cluster nodes are assigned public IPv4 addresses. MATLAB client machines communicate with the cluster using the public DNS names of the headnode and worker nodes. Use this setting for clusters with public internet access.

- `PrivateIP`: The cluster uses the primary private IPv4 addresses of the headnode and worker nodes for client-to-cluster and intra-cluster communication. Use this setting when DNS name resolution is not required for the cluster nodes.

- `PrivateDNS`: The cluster nodes expose private DNS names of the form `hostname.dns_search_suffix`, where `hostname` is the [local name](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/understanding-ec2-instance-hostnames-domains.html) of the EC2 instance and `dns_search_suffix` is the domain name specified in your VPC's DHCP option set. For details, see the AWS documentation on [DHCP option sets in Amazon VPC](https://docs.aws.amazon.com/vpc/latest/userguide/VPC_DHCP_Options.html).
    * Amazon Provided DNS: If your VPC uses the default Amazon DNS, no extra setup is required for clients within the same VPC. If the client is in a peered VPC, you must enable DNS resolution for the peering connection. For details, see the AWS documentation on [Enable DNS resolution for a VPC peering connection](https://docs.aws.amazon.com/vpc/latest/peering/vpc-peering-dns.html).
    * Custom DNS Server: If you use a custom DNS server or connect from an on-premises network, ensure that the "A records" for the private DNS names of the headnode and worker nodes are automatically registered with your DNS service at startup. MATLAB client machines must be able resolve these DNS names, otherwise, job submissions will fail.

> Note: For MATLAB R2022b and older releases, use `PrivateDNS` (or `PublicDNS`) as these releases do not support `PrivateIP` as the communication mode.


## Port Requirements

Before you can use your MATLAB Parallel Server cluster, you must configure certain required ports on the cluster and client firewall. These ports allow your client machine to connect to the cluster headnode and facilitate communication between the cluster nodes. 

### Cluster Nodes 

For details about the port requirements for cluster nodes, see this information from MathWorks® Support Team on MATLAB Answers: [How do I configure MATLAB Parallel Server using the MATLAB Job Scheduler to work within a firewall?]( https://www.mathworks.com/matlabcentral/answers/94254-how-do-i-configure-matlab-parallel-server-using-the-matlab-job-scheduler-to-work-within-a-firewall). 

Additionally, if your client machine is outside the cluster’s network, then you must configure the network security group of your cluster to allow incoming traffic from your client machine on the following ports. For information on how to configure your network security group, see [Configure security group rules](https://docs.aws.amazon.com/vpc/latest/userguide/working-with-security-group-rules.html). To troubleshoot, see this [page](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/TroubleshootingInstancesConnecting.html). 

| Required ports                | Description                                                                           |
| ----------------------------- | ------------------------------------------------------------------------------------- |
| TCP 27350 to 27358 + 4*N      | For connecting to the job manager on the cluster headnode and to the worker nodes for parallel pools. Calculate the required ports based on N, the maximum number of workers on any single node across the entire cluster.  |
| TCP 443                       |If you are using online licensing, you must open this port for outbound communication from all cluster machines. If you’re using Network License Manager instead, then you must configure ports as listed on [Network License Manager for MATLAB on Amazon Web Services](https://github.com/mathworks-ref-arch/license-manager-for-matlab-on-aws?tab=readme-ov-file#networking-resources). |
| TCP 22                        |  SSH access to the cluster nodes.                                                      |

*Table 1: Outgoing port requirements*

## CloudWatch Logs and Metrics
CloudWatch logs enables you to access logs from all the resources in your stack in a single place. To use CloudWatch logs, enable the feature "Configure CloudWatch logging for the MATLAB instance" while deploying the stack. Once you deploy the stack, you can access your logs and metrics in the "Outputs" of the stack by clicking the link next to "CloudWatchLogs" and  "CloudWatchMetrics", respectively. Note that if you delete the stack, the CloudWatch logs are also deleted but the CloudWatch metrics persist. For more information, see [What is Amazon CloudWatch Logs?](https://docs.aws.amazon.com/AmazonCloudWatch/latest/logs/WhatIsCloudWatchLogs.html).

## Use Autoscaling

To optimize the number of Amazon EC2&reg; instances running MATLAB workers, enable autoscaling by setting `Enable instance autoscaling` to `Yes` when you create the stack. Autoscaling is optional and is disabled by default.

When autoscaling is disabled, the AWS Auto Scaling group deploys `Number of worker nodes` instances. To change the number of worker nodes, use the AWS Management Console.

If you enable autoscaling, the [desired capacity](https://docs.aws.amazon.com/autoscaling/ec2/userguide/asg-capacity-limits.html) of the AWS Auto Scaling group is regulated by the number of workers needed by the cluster. The number of Amazon EC2 instances is initially set at `Number of worker nodes`. This number fluctuates between the `Minimum` and `Maximum number of worker nodes`. To change these limits after you create the stack, use the AWS Management Console. 

To change the amount of time idle worker nodes are preserved, adjust the value of the tag `mwWorkerIdleTimeoutMinutes` in the Auto Scaling group (default: 10 minutes). See https://docs.aws.amazon.com/autoscaling/ec2/userguide/add-tags.html#add-tags-console to find the steps to modify tags on an Auto Scaling group.

To disable autoscaling in a deployed stack, redeploy the stack with autoscaling disabled.

## Automatically terminate the MATLAB Parallel Server cluster

Use the `Automatically Terminate Cluster` parameter while deploying the cluster to manage costs efficiently. You can choose one of these options:

* `Disable auto-termination` (default): No auto-termination. Use this option to fully disable this feature.
* `Never`: No auto-termination but can be enabled after deployment.
* `When cluster is idle`: Terminates the cluster when it is idle for about 10 minutes (30 minutes at startup).
* `After x hours`: Terminates the cluster after 'x' hours (where `x` is between 1 and 24).

When the cluster is auto-terminated, the headnode EC2 instance is stopped and all worker EC2 instances in the Auto-Scaling group are deleted. To use the cluster again, restart the headnode.

To modify the termination policy after deploying the cluster, edit the value of the tag `mw-autoshutdown` that is attached to the headnode. Set the value of the tag to either `never`, `on_idle`, or `After x hours`, where x must be an integer between 1 and 24.

## Cluster File System and Storage

### Cluster Shared Storage

* **Persisted Storage:** If you have enabled the shared storage, the cluster offers persisted shared storage mounted at `/shared/persisted`. This storage is shared among all worker nodes and persists between cluster runs. You can choose between two types of persisted storage:
  - **Amazon EFS (Elastic File System):** Fully managed, scalable file storage that can grow and shrink automatically.
  - **Amazon EBS (Elastic Block Store):** Block-level storage volumes that can be attached to EC2 instances.

* **Temporary Storage:** Temporary shared storage is available at `/shared/tmp`. This storage is shared among worker nodes but is not retained between cluster runs. Use it for temporary and intermediate data that you need to access from multiple worker nodes. The storage size varies with instance type and is only available for instances with ephemeral storage (NVMe instance store).

### Local Machine Storage

* **Instance Storage:** Depending on the selected EC2 instance type, some instances may have local, ephemeral storage. When available, NVMe instance store volumes are mounted at `/mnt/localnvme*`. Additional EBS volumes are mounted at `/mnt/localebs*`. The availability and size of instance storage vary based on the EC2 instance type chosen. Use this storage for temporary, instance-specific data processing but not for persistent data storage.


### Cost Considerations

* **EFS:** Billed based on the amount of data stored and the throughput used. This option is cost-effective when your workloads vary and when you need to scale storage independently of compute resources. For details, see [EFS Pricing (AWS)](https://aws.amazon.com/efs/pricing/).
* **EBS:** Charged by the amount of provisioned storage, regardless of how much is actually used. This option is more cost-effective for predictable, steady-state workloads. For details, see [EFS Pricing (AWS)](https://aws.amazon.com/ebs/pricing/).
* **Ephemeral Storage:** This option is included in the EC2 instance price, making it cost-effective for temporary storage needs.

Consider your workload characteristics, data access patterns, and budget when choosing between EFS and EBS for persisted storage. The cluster setup allows flexibility in storage configuration to optimize for your specific requirements and cost constraints.



## MATLAB Job Scheduler Configuration

By default, MATLAB Job Scheduler (MJS) is configured to manage a wide range of cluster uses.

To change the MJS configuration for advanced use cases, replace the default `mjs_def` with your own file using the template parameter `OptionalUserCommand`. This overwrites all MJS startup parameters, except for *DEFAULT_JOB_MANAGER_NAME*, *HOSTNAME*, and *SHARED_SECRET_FILE*. To learn more about the MJS startup parameters and to edit them, see [Define MATLAB Job Scheduler Startup Parameters](https://www.mathworks.com/help/matlab-parallel-server/define-startup-parameters.html).
For example, to retrieve and use your edited `mjs_def` from a storage service (e.g. Amazon S3), set the `OptionalUserCommand` to the following:
```
wget --output-document=/usr/local/matlab/toolbox/parallel/bin/mjs_def.sh https://<your_bucket>.s3.amazonaws.com/mjs_def.sh && rm /opt/mathworks/startup/*_edit-mjs-def.sh
```

## Nested Stacks

This CloudFormation template uses nested stacks to reference templates used by multiple reference architectures. For details, see the [MathWorks Infrastructure as Code Building Blocks](https://github.com/mathworks-ref-arch/iac-building-blocks) repository.

## Deploy Cluster in a Custom Region

MathWorks provides prebuilt Amazon Machine Images (AMIs) only in the regions listed in [Step 1. Deploy the Template](#step-1-deploy-the-template). To deploy a cluster in a different region, follow these steps.

1.  Use this AWS quick-create link to copy the latest MATLAB Parallel Server AMI on Linux into your AWS account. Clicking the link opens a CloudFormation template with prepopulated fields.
    [![alt text](https://s3.amazonaws.com/cloudformation-examples/cloudformation-launch-stack.png "Copy an AMI into your AWS account")](https://console.aws.amazon.com/cloudformation/home#/stacks/create/review?templateURL=https://mathworks-reference-architectures-templates.s3.amazonaws.com/copy-ami-lambda/{{ copy_ami_parameters.copy_ami_lambda_version }}/copy-ami-lambda.yml&stackName=Copy-of-MATLAB-Parallel-Server-{{ CURRENT_RELEASE }}-AMI&param_SourceAmiId={{ copy_ami_parameters.copy_source_ami_id }}&param_SourceRegion={{ copy_ami_parameters.copy_source_ami_region }}&param_AmiName=Copy%20of%20MATLAB%20Parallel%20Server%20Linux%20{{  CURRENT_RELEASE }}&param_ReferenceTag=https://github.com/mathworks-ref-arch/matlab-parallel-server-on-aws&param_MWTemplateUrl={{ template_url }})

2.  Set the AWS region in the AWS console to your desired region.

3.  Deploy the template. This step copies the AMI to the desired region. Copying takes 5 to 15 minutes.

4.  When your AMI is ready, use the `LaunchClusterWithCopiedAmi` link in the outputs tab to deploy a cluster in your desired region. You can also share this link or the Custom AMI ID with others in your AWS account to allow them to deploy clusters using the same AMI.

You are responsible for the costs associated with the storage of this AMI and its snapshots in your AWS account. To reduce costs, delete this AMI and the snapshots if you no longer need them. To delete the AMI, navigate to the copied AMI in the AWS console using the link in the Outputs tab of the stack. Choose `Actions`, then `Deregister AMI`. Select the option `Delete associated snapshots` to also delete the associated snapshot.

## Troubleshooting

If your stack fails to create, check the events section of the CloudFormation console. This section indicates which resources caused the failure and why.

If you are unable to validate the cluster after creating the stack, check the logs on the instances to diagnose the error.

When using SSH to connect to the instance, login as `ubuntu`.

The logs are output to /var/log on the instance nodes; the files of interest are cloud-init.log, cloud-init-output.log and all the logs under /var/log/mathworks/.

If your cluster is unable to create new workers, you encounter scaling errors. To troubleshoot these issues, see [Resolve Scaling Issues in the Cloud](https://www.mathworks.com/help/matlab-parallel-server/resolve-scaling-issues-in-the-cloud.html).

----

Copyright 2024-2026 The MathWorks, Inc.

----
