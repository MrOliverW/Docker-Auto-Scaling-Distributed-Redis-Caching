flowchart LR
    Client["Client (Browser / Load Test)"] --> NGINX["NGINX Load Balancer (:8080)"]
    NGINX --> Web1["Web Replica 1 (Node.js)"]
    NGINX --> Web2["Web Replica 2..6 (Auto-Scaled)"]
    Web1 <--> Redis[("Shared Redis Cache (60s TTL)")]
    Web2 <--> Redis
    Auto["autoscaler.ps1 (CPU Monitor)"] -.->|"Scales 2–6"| Web2