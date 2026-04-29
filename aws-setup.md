
I have a aws account but how would I gain aws-sso-portal access

I have a aws account that I am the administrator of.
From this account I created a user Mike with admin rights
How would I give Mike aws-sso-portal access

To give Mike access to the AWS access portal,
you must understand a critical distinction in AWS: IAM users (created in IAM)
cannot log in to the AWS access portal.

The AWS access portal is tied directly to AWS IAM Identity Center (formerly AWS SSO).
To give Mike access to that portal, you must create a new Identity Center user
for her and map her to the appropriate permissions.

Follow these steps to grant Mike access to the portal:
1. Create Mike in IAM Identity Center
- Open the IAM Identity Center Console.
- Click Users in the left-hand navigation pane and choose Add user.
- Enter a unique username, an active email address, and her first/last name.
- Under Password, select Send an email to this user with password setup instructions.
- Complete the step to add the user.
  Mike will receive an email from AWS with an invitation and a link to set up her portal password.

2. Create an Admin Permission Set
- In the left navigation pane, go to Permission sets and click Create permission set.
- Select Predefined permission set and choose AdministratorAccess.
- Click Next, keep the default settings
  (like the 1-hour session duration, unless you wish to change it), and click Create.

3. Assign Mike to Your AWS Account
- In the left navigation pane, choose AWS accounts under Multi-account permissions.
- Select the checkbox next to the specific AWS account you want Mike to access.
- Click the Assign users or groups button.
- On the Users tab, find and select the check box next to Mike and click Next.
- On the Select permission sets page, select the AdministratorAccess permission set you just created.
- Review the details and click Submit.

Result:
Mike can now log in to your custom AWS access portal
URL using the credentials she creates from the email invitation.
Once logged in, she will see the assigned AWS account
and can open the AWS Management Console with admin rights directly from the portal


# Now to setup sso
aws configure sso --profile iq-dev
- SSO session name: fedgranthub
- SSO start URL: https://d-9066200473.awsapps.com/start/
- SSO region: us-east-1
- SSO registration scopes:  (press ENTER)
