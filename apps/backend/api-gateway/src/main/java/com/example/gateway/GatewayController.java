package com.example.gateway;

import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class GatewayController {

    /**
     * Health-check endpoint for API Gateway.
     * Used by ALB target group health check path `/api/gateway/health`.
     */
    @GetMapping("/api/gateway/health")
    public ResponseEntity<String> healthCheck() {
        return ResponseEntity.ok("Gateway is OK");
    }
}
