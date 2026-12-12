# Docker Auto-Scaling & Distributed Redis Caching

![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white)
![Node.js](https://img.shields.io/badge/Node.js-Express-339933?logo=nodedotjs&logoColor=white)
![Redis](https://img.shields.io/badge/Redis-Cache--Aside-DC382D?logo=redis&logoColor=white)
![NGINX](https://img.shields.io/badge/NGINX-Dynamic_Load_Balancer-009639?logo=nginx&logoColor=white)

A horizontally scalable web service demonstrating the **Cache-Aside (Lazy-Loading)** pattern with a shared **Redis** instance, **NGINX** dynamic DNS load balancing, and an automated **CPU-based container autoscaler** with anti-flapping stabilization cooldowns.

---

## System Architecture

```mermaid
flowchart LR
    Client["Client (Browser / Load Test)"] --> NGINX["NGINX Load Balancer (:8080)"]
    NGINX --> Web1["Web Replica 1 (Node.js)"]
    NGINX --> Web2["Web Replica 2..6 (Auto-Scaled)"]
    Web1 <--> Redis[("Shared Redis Cache (60s TTL)")]
    Web2 <--> Redis
    Auto["autoscaler.ps1 (CPU Monitor)"] -.->|"Scales 2–6"| Web2
