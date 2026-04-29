# Introduction
To integrate SAML with your personal AWS account,
using a Free Okta Developer Edition account is the best path.
It’s industry-standard, free for small-scale use,
and provides the exact SAML metadata XML you need.


# Setting up Okta for an administrator
Here is the step-by-step guide to getting that XML and linking it to AWS.

## Step 1: Create a Free Okta Developer Account
1. Go to developer.okta.com/signup.
2. Follow the prompts to set up your organization (e.g., fedgranthub-dev.okta.com).

## Step 2: Create the "AWS IAM Identity Center" App in Okta
1. Log into your Okta Admin Dashboard.
2. Go to Applications > Applications in the left sidebar.
3. Click Browse App Catalog.
4. Search for "AWS IAM Identity Center" (this is the modern version of AWS SSO).
5. Click Add Integration.
6. Give it a name (e.g., AWS-IQ-Dev) and click Done.

## Step 3: Obtain the SAML Metadata XML
This is what you specifically asked for.
1. In your new Okta AWS Application, click on the Sign On tab.
2. Scroll down to the SAML Setup section.
3. Look for a blue link or button that says "View SAML setup instructions"
   or a link labeled "Identity Provider metadata".
4. Right-click that link and select "Save Link As...".
5. Save it as okta-metadata.xml.
   - Alternatively: If it opens in a new tab as code, copy all the XML text,
     paste it into a text editor (VS Code/Notepad), and save it as .xml.

## Step 4: Upload the Metadata to AWS
Since you are using a single account (iq-dev)
but planning for a multi-account future,
you should use AWS IAM Identity Center (formerly AWS SSO)
rather than the old "IAM SAML Provider" method.
1. Log into the AWS Console of your iq-dev account.
2. Search for IAM Identity Center.
3. Click Enable.
4. Go to Settings > Management and look for Identity Source.
5. Click Actions > Change identity source.
6. Select External Identity Provider.
7. Service Provider metadata: AWS will give you a
   "Metadata URL" and "ACS URL."
   (You’ll need to copy these back into the Okta "Sign On"
   settings tab to finish the handshake).
8. Identity Provider metadata:
   This is where you Upload the XML file you just got from Okta.
9. Click Next and Finish.


-----------------------------------------------------------------------------
# Setting up Okta for a user

## Step 1 — Give Okta user Mike a password
In Okta Admin:
- Directory → People → Mike → Reset Password
- Set a temporary password or send a reset email.
- This allows Mike to authenticate during the SAML flow.

## Step 2 — Assign Mike to the AWS Client VPN SAML Application
- Your Okta SAML app (the one whose metadata you used in Terragrunt) must be assigned to the user.
- In Okta Admin:
- Applications → Applications → Your AWS Client VPN SAML App → Assign → Assign to People → Mike

## Step 3 — Ensure the SAML app is configured for AWS Client VPN
Your Okta SAML app must include:
- AWS Client VPN ACS URL
  (from AWS IAM Identity Center or the CloudPosse module output)
- Audience URI
- Correct NameID format
- Correct certificate


-----------------------------------------------------------------------------
# Setting up AWS VPN Client
Config saved to
    C:\Users\mkosior\Downloads\fedgranthub-vpn.ovpn
Now
## Step 1 — Install AWS Client VPN (required for SAML/federated auth):
Download from: https://aws.amazon.com/vpn/client-vpn-download/

## Step 2 — Import the config:
- Open AWS VPN Client
- File → Manage Profiles → Add Profile
- Browse to C:\Users\mkosior\Downloads\fedgranthub-vpn.ovpn
- Give it a name like FedGrantHub Dev

## Step 3 — Connect:
- Select the profile and click Connect
 - It will open a browser window for SAML authentication —
   log in with your federated credentials
   (same as your AWS SSO login for the fedgranthub portal)

## Step 4 — Access the app:
Once connected, open a browser or PowerShell:
    Invoke-WebRequest http://10.0.1.237

## Errors
In AWS VPN Client when it pops up I get OKTA User is not assigned to this application.

That's an Okta admin issue — mike.kosior@sunrise-beverage.com
hasn't been assigned to the Okta application that backs the VPN SAML auth.
This is unrelated to the infrastructure config; it's a user assignment in Okta.

Whoever administers your Okta org needs to:
1. Log into the Okta Admin Console (https://your-org.okta.com/admin)
2. Go to Applications → Applications
3. Find the app tied to the AWS Client VPN (likely named something like "AWS Client VPN" or "FedGrantHub VPN")
4. Go to the Assignments tab
5. Click Assign → Assign to People and add mike.kosior@sunrise-beverage.com

If you are the Okta admin, you can do this yourself. If not, you'll need to ask whoever manages the Okta org for Sunrise Beverage to assign you to that application.

Do you have Okta admin access?