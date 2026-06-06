# Cloud-Native Path-Based Routing Digital Library

## 📖 Project Overview
This project demonstrates a fully automated, Infrastructure-as-Code (IaC) deployment of a digital library system on Microsoft Azure. Rather than hosting the entire application on a single monolithic server, the I decoupled different library genres (Sci-Fi, Fiction, Biography, Mystery) into dedicated, isolated backend Virtual Machines. 

Traffic is efficiently managed and routed to the correct backend pool using an **Azure Application Gateway** configured for Layer 7 Path-Based Routing.

**The Problem it Solves:** Traditional single-server deployments suffer from single points of failure and scaling inefficiencies. By decoupling the application, if the "Sci-Fi" section experiences a massive spike in traffic, that specific node can be scaled independently without wasting compute resources on the rest of the application. Furthermore, it completely removes public IP exposure for the backend servers, significantly enhancing the security posture.

## 🛠️ Technology Stack
* **Cloud Provider:** Microsoft Azure
* **Infrastructure as Code (IaC):** Terraform
* **Load Balancing / Routing:** Azure Application Gateway (Standard_v2)
* **Compute:** Azure Linux Virtual Machines (Ubuntu 22.04 LTS)
* **Web Server:** Nginx
* **Frontend:** HTML5, CSS3, Vanilla JavaScript (Injected via Cloud-Init)

## 🏗️ Architecture Design
1. **Virtual Network (VNet):** A dedicated `/16` network divided into strict `/24` subnets for the frontend (Application Gateway) and backend (VMs).
2. **Layer 7 Routing:** An Application Gateway acts as the single public entry point. It inspects the URL path (e.g., `/scifi/` or `/mystery/`) and dynamically forwards the request to the corresponding internal VM.
3. **Private Compute:** The 4 backend Nginx servers have **no Public IPs**. They are entirely shielded from the public internet.

## 🚧 Challenges Faced & Solutions

During development, several architectural and configuration hurdles were overcome:

* **Deprecated TLS Security Policies:** * *Issue:* Azure rejected the Application Gateway deployment because Terraform defaulted to a deprecated 2015 SSL policy (TLS 1.0/1.1 vulnerabilities).
  * *Resolution:*  I explicitly declared a modern security policy (`AppGwSslPolicy20220101`) in the Terraform configuration to enforce TLS 1.2+, aligning with current cloud security compliance standards.
* **Backend Path Overrides:** * *Issue:* The Gateway successfully routed traffic, but I met with default Nginx welcome pages instead of the custom web apps. The App Gateway was rewriting the paths to the root (`/`) before hitting the backend.
  * *Resolution:* Removed the `path = "/"` override in the `backend_http_settings` block, ensuring the Gateway passed the exact path (e.g., `/fiction/`) transparently to the backend servers.

## 🧠 Core Learnings & Conceptual Growth

* **Zero-Touch Provisioning via `custom_data` (Cloud-Init):**I  learned how to inject bash scripts directly into the Terraform deployment. This allowed the VMs to automatically update packages, install Nginx, and dynamically generate the HTML/CSS/JS web files on their first boot—completely eliminating the need for manual SSH configuration.
* **Cryptographic Keys & SSH Security:** I learned about SSH authentication. While a standard 2048-bit RSA key was used for basic access, explored the implementation of **Ed25519** keys, which utilize Elliptic Curve Cryptography for faster generation, shorter key lengths, and superior security profiles against brute-force attacks.
* **The "Jumpbox" (Bastion) Pattern:** To bypass Azure Student subscription limits (max 3 Public IPs), I learned the Bastion Host architectural pattern. By routing SSH access through a single, hardened "Jumpbox" VM, I was able to securely manage the entirely private backend VMs using **SSH Agent Forwarding** (`ssh -A`), vastly reducing the infrastructure's attack surface.

## 🚀 How to Deploy

1. Clone this repository.
2. Ensure Azure CLI and Terraform are installed and authenticated (`az login`).
3. Run `terraform init` to download the required AzureRM providers.
4. Run `terraform plan` to verify the execution state.
5. Run `terraform apply -auto-approve` to provision the infrastructure.
6. Once completed, Terraform will output the `app_gateway_url`. Append a genre path (e.g., `http://<IP_ADDRESS>/biography/`) to access the library.
7. **Clean up:** Run `terraform destroy -auto-approve` to tear down the infrastructure and prevent recurring costs.