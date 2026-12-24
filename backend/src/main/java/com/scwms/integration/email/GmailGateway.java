
package com.scwms.integration.email;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientResponseException;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.http.MediaType;

import java.util.*;
import java.nio.charset.StandardCharsets;

import com.scwms.integration.email.entity.EmailDispatch;

import static com.scwms.common.Api.email;

@Component
public class GmailGateway {

    private final RestClient http;
    private final String clientId, secret, refresh, sender;

    public GmailGateway(
            RestClient http,
            @Value("${scwms.gmail.client-id}") String clientId,
            @Value("${scwms.gmail.client-secret}") String secret,
            @Value("${scwms.gmail.refresh-token}") String refresh,
            @Value("${scwms.gmail.sender}") String sender) {

        this.http = http;
        this.clientId = clientId;
        this.secret = secret;
        this.refresh = refresh;
        this.sender = sender;
    }

    public record Outcome(
            String status,
            String messageId,
            String threadId
    ) {}

    // Existing supplier email integration.
    public Outcome send(EmailDispatch d) {
        return send(d.recipient(), d.subject(), d.content());
    }

    // Shared email sending method.
    public Outcome send(
            String recipient,
            String subject,
            String content) {

        String token, raw;

        try {
            if (subject == null
                    || subject.contains("\r")
                    || subject.contains("\n")
                    || content == null) {
                return new Outcome("FAILED", null, null);
            }

            String from = email(sender);
            String to = email(recipient);

            var form = new LinkedMultiValueMap<String, String>();

            form.add("client_id", clientId);
            form.add("client_secret", secret);
            form.add("refresh_token", refresh);
            form.add("grant_type", "refresh_token");

            var response = http.post()
                    .uri("https://oauth2.googleapis.com/token")
                    .contentType(MediaType.APPLICATION_FORM_URLENCODED)
                    .body(form)
                    .retrieve()
                    .body(Map.class);

            if (response == null
                    || !(response.get("access_token") instanceof String s)) {
                return new Outcome("FAILED", null, null);
            }

            token = s;

            String body = Base64.getMimeEncoder(
                    76, "\r\n".getBytes(StandardCharsets.US_ASCII)
            ).encodeToString(
                    content.getBytes(StandardCharsets.UTF_8)
            );

            String encodedSubject = "=?UTF-8?B?"
                    + Base64.getEncoder().encodeToString(
                    subject.getBytes(StandardCharsets.UTF_8))
                    + "?=";

            String mime =
                    "From: " + from + "\r\n"
                            + "To: " + to + "\r\n"
                            + "Subject: " + encodedSubject + "\r\n"
                            + "MIME-Version: 1.0\r\n"
                            + "Content-Type: text/plain; charset=UTF-8\r\n"
                            + "Content-Transfer-Encoding: base64\r\n\r\n"
                            + body;

            raw = Base64.getUrlEncoder()
                    .withoutPadding()
                    .encodeToString(
                            mime.getBytes(StandardCharsets.UTF_8)
                    );

        } catch (Exception ex) {
            return new Outcome("FAILED", null, null);
        }

        try {
            var response = http.post()
                    .uri("https://gmail.googleapis.com/gmail/v1/users/me/messages/send")
                    .headers(h -> h.setBearerAuth(token))
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(Map.of("raw", raw))
                    .retrieve()
                    .body(Map.class);

            if (response == null
                    || !(response.get("id") instanceof String id)) {
                return new Outcome("UNKNOWN", null, null);
            }

            return new Outcome(
                    "SENT",
                    id,
                    Objects.toString(response.get("threadId"), null)
            );

        } catch (RestClientResponseException ex) {
            return new Outcome(
                    ex.getStatusCode().is4xxClientError()
                            && ex.getStatusCode().value() != 408
                            ? "FAILED" : "UNKNOWN",
                    null,
                    null
            );

        } catch (Exception ex) {
            return new Outcome("UNKNOWN", null, null);
        }
    }
}
