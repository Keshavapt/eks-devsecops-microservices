package com.example.notification;

import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/notifications")
public class NotificationController {

    /** Health probe target for ALB / K8s readiness checks. */
    @GetMapping("/health")
    public ResponseEntity<String> health() {
        return ResponseEntity.ok("notification-service is OK");
    }

    /** Stub resource — Redis-backed cart storage wired in a later stage. */
    @GetMapping("/{userId}")
    public Map<String, Object> getCart(@PathVariable String userId) {
        return Map.of("userId", userId, "items", List.of());
    }
}
