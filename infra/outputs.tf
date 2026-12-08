output "container_id" {
  description = "VMID of the VictoriaLogs container"
  value       = proxmox_virtual_environment_container.victorialogs.vm_id
}

output "container_ip" {
  description = "IPv4 address of the container"
  value       = local.container_ip
}

output "web_ui_url" {
  description = "VictoriaLogs web UI (LAN only, basic auth)"
  value       = "http://${local.container_ip}:9428/select/vmui/"
}
