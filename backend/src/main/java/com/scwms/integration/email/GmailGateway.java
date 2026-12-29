package com.scwms.integration.email;

import com.scwms.integration.email.entity.EmailDispatch;

/** Contract for GmailGateway; implemented by Spring-managed GmailGatewayImpl. */
public interface GmailGateway {
    public record Outcome(
            String status,
            String messageId,
            String threadId
    ) {}

    Outcome send(EmailDispatch d);

    Outcome send(
            String recipient,
            String subject,
            String content);

}
