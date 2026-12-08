# ---- Proxmox connection ----------------------------------------------------

variable "proxmox_endpoint" {
  description = "Proxmox API endpoint, e.g. https://192.168.1.10:8006/"
  type        = string
}

variable "proxmox_tls_insecure" {
  description = "Skip TLS verification (true for a self-signed Proxmox cert)"
  type        = bool
  default     = true
}

variable "proxmox_username" {
  description = "Real Proxmox user for operations tokens can't do (setting keyctl etc.). Must be root@pam."
  type        = string
  default     = "root@pam"
}

variable "proxmox_password" {
  description = "Password for proxmox_username (the Proxmox host's root@pam password)."
  type        = string
  sensitive   = true
}

variable "proxmox_node" {
  description = "Name of the Proxmox node to create the container on"
  type        = string
}

# ---- Container template ----------------------------------------------------

variable "template_url" {
  description = "URL of the LXC template to download onto the node"
  type        = string
  default     = "http://download.proxmox.com/images/system/ubuntu-24.04-standard_24.04-2_amd64.tar.zst"
}

variable "template_datastore_id" {
  description = "Datastore to store the downloaded template on"
  type        = string
  default     = "local"
}

# ---- Container -------------------------------------------------------------

variable "container_id" {
  description = "VMID for the container (null lets Proxmox pick one)"
  type        = number
  default     = null
}

variable "hostname" {
  description = "Container hostname"
  type        = string
  default     = "hosted-victorialogs"
}

variable "cpu_cores" {
  description = "vCPU cores (VictoriaLogs is light at home-lab volumes)"
  type        = number
  default     = 1
}

variable "memory_mb" {
  description = "RAM in MiB (VictoriaLogs uses ~100 MB at home-lab volumes; the rest is headroom for queries and Docker)"
  type        = number
  default     = 1024
}

variable "datastore_id" {
  description = "Datastore for the container root filesystem"
  type        = string
  default     = "local-lvm"
}

variable "rootfs_size_gb" {
  description = "Root filesystem size in GiB (OS, Docker and the VictoriaLogs image)"
  type        = number
  default     = 8
}

variable "storage_datastore_id" {
  description = "Datastore for the log data mount point"
  type        = string
  default     = "local-lvm"
}

variable "data_size_gb" {
  description = "Size of the log data mount point in GiB (thin-provisioned; docker-compose.yml caps usage below this)"
  type        = number
  default     = 10
}

# ---- Networking ------------------------------------------------------------

variable "container_ip_cidr" {
  description = "Static IPv4 address in CIDR form, e.g. 192.168.1.60/24"
  type        = string
}

variable "container_gateway" {
  description = "IPv4 gateway for the container"
  type        = string
}

variable "dns_servers" {
  description = "DNS servers for the container"
  type        = list(string)
  default     = ["192.168.1.1"]
}

variable "network_bridge" {
  description = "Proxmox bridge the container's NIC attaches to"
  type        = string
  default     = "vmbr0"
}

# ---- Access ----------------------------------------------------------------

variable "ssh_public_key_path" {
  description = "Public key injected into the container's root account (Ansible connects with the matching private key). Relative paths resolve from the infra/ working dir."
  type        = string
  default     = "../ansible/secrets/deploy_key.pub"
}
