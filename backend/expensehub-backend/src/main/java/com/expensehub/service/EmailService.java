package com.expensehub.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Service;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.List;
import java.util.Map;

@Service
@RequiredArgsConstructor
@Slf4j
public class EmailService {

    private static final String RESEND_API_URL =
            "https://api.resend.com/emails";

    private final ObjectMapper objectMapper;

    @Value("${resend.api-key}")
    private String resendApiKey;

    @Value("${resend.from-email}")
    private String fromEmail;

    @Value("${app.base-url}")
    private String baseUrl;

    private final HttpClient httpClient = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(15))
            .build();

    @Async
    public void sendVerificationEmailAsync(
            String toEmail,
            String otp,
            String linkToken
    ) {
        try {
            sendVerificationEmail(toEmail, otp, linkToken);
        } catch (Exception e) {
            log.error(
                    "Async verification email failed for {}",
                    toEmail,
                    e
            );
        }
    }

    public void sendVerificationEmail(
            String toEmail,
            String otp,
            String linkToken
    ) {
        validateEmailInputs(toEmail, otp, linkToken);

        String verificationLink =
                baseUrl + "/api/auth/verify-email?token=" + linkToken;

        String subject = "Verify your ExpenseHub account";

        String html = """
                <div style="font-family:Arial,sans-serif;max-width:520px;margin:auto;padding:24px;">
                    <h2 style="color:#0F766E;">Welcome to ExpenseHub</h2>
                    <p>Please verify your email address to activate your account.</p>

                    <p style="margin:28px 0;">
                        <a href="%s"
                           style="background:#0F766E;color:white;padding:14px 28px;
                                  text-decoration:none;border-radius:12px;font-weight:bold;">
                            Verify my email
                        </a>
                    </p>

                    <p>Or enter this 6-digit code in the ExpenseHub app:</p>

                    <h1 style="letter-spacing:8px;color:#0F766E;">%s</h1>

                    <p style="color:#666;font-size:13px;">
                        This code and link expire in 10 minutes.
                        If you did not create an account, ignore this email.
                    </p>
                </div>
                """.formatted(verificationLink, otp);

        sendEmailViaResend(
                toEmail,
                subject,
                html,
                "verification email"
        );
    }

    @Async
    public void sendPasswordResetEmailAsync(
            String toEmail,
            String token
    ) {
        try {
            sendPasswordResetEmail(toEmail, token);
        } catch (Exception e) {
            log.error(
                    "Async password reset email failed for {}",
                    toEmail,
                    e
            );
        }
    }

    public void sendPasswordResetEmail(String toEmail, String token) {
        if (toEmail == null || toEmail.isBlank()) {
            throw new IllegalArgumentException("Email address is required");
        }

        if (token == null || token.isBlank()) {
            throw new IllegalArgumentException("Password reset token is required");
        }

        String resetLink =
                baseUrl + "/api/auth/reset-password?token=" + token;

        String subject = "Reset your ExpenseHub password";

        String html = """
                <div style="font-family:Arial,sans-serif;max-width:520px;margin:auto;padding:24px;">
                    <h2 style="color:#0F766E;">Reset your password</h2>
                    <p>Tap the button below to choose a new password.</p>

                    <p style="margin:28px 0;">
                        <a href="%s"
                           style="background:#0F766E;color:white;padding:14px 28px;
                                  text-decoration:none;border-radius:12px;font-weight:bold;">
                            Reset password
                        </a>
                    </p>

                    <p style="color:#666;font-size:13px;">
                        This link expires in 1 hour.
                        If you did not request this, ignore this email.
                    </p>
                </div>
                """.formatted(resetLink);

        sendEmailViaResend(
                toEmail,
                subject,
                html,
                "password reset email"
        );
    }

    @Async
    public void sendPasswordResetOtpEmailAsync(
            String toEmail,
            String otp
    ) {
        try {
            sendPasswordResetOtpEmail(toEmail, otp);
        } catch (Exception e) {
            log.error(
                    "Async password reset OTP email failed for {}",
                    toEmail,
                    e
            );
        }
    }

    public void sendPasswordResetOtpEmail(String toEmail, String otp) {
        validateEmailInputs(toEmail, otp, null);

        String subject = "Your ExpenseHub password reset code";

        String html = """
                <div style="font-family:Arial,sans-serif;max-width:520px;margin:auto;padding:24px;">
                    <h2 style="color:#0F766E;">Reset your password</h2>
                    <p>Enter this 6-digit code in the ExpenseHub app to reset your password.</p>

                    <h1 style="letter-spacing:8px;color:#0F766E;">%s</h1>

                    <p style="color:#666;font-size:13px;">
                        This code expires in 10 minutes.
                        If you did not request a password reset, ignore this email.
                    </p>
                </div>
                """.formatted(otp);

        sendEmailViaResend(
                toEmail,
                subject,
                html,
                "password reset OTP email"
        );
    }

    private void sendEmailViaResend(
            String toEmail,
            String subject,
            String htmlContent,
            String emailType
    ) {
        try {
            Map<String, Object> requestBody = Map.of(
                    "from", fromEmail,
                    "to", List.of(toEmail),
                    "subject", subject,
                    "html", htmlContent
            );

            String jsonBody = objectMapper.writeValueAsString(requestBody);

            HttpRequest request = HttpRequest.newBuilder()
                    .uri(URI.create(RESEND_API_URL))
                    .timeout(Duration.ofSeconds(20))
                    .header(
                            "Authorization",
                            "Bearer " + resendApiKey
                    )
                    .header("Content-Type", "application/json")
                    .POST(HttpRequest.BodyPublishers.ofString(jsonBody))
                    .build();

            HttpResponse<String> response = httpClient.send(
                    request,
                    HttpResponse.BodyHandlers.ofString()
            );

            if (response.statusCode() < 200 || response.statusCode() >= 300) {
                log.error(
                        "Resend returned status {} for {}: {}",
                        response.statusCode(),
                        toEmail,
                        response.body()
                );

                throw new RuntimeException(
                        "Failed to send " + emailType
                                + ". Please try again later."
                );
            }

            log.info(
                    "{} sent successfully to {}",
                    emailType,
                    toEmail
            );

        } catch (Exception e) {
            log.error(
                    "Failed to send {} to {}",
                    emailType,
                    toEmail,
                    e
            );

            throw new RuntimeException(
                    "Failed to send " + emailType
                            + ". Please try again later.",
                    e
            );
        }
    }

    private void validateEmailInputs(
            String toEmail,
            String otp,
            String linkToken
    ) {
        if (toEmail == null || toEmail.isBlank()) {
            throw new IllegalArgumentException("Email address is required");
        }

        if (otp == null || otp.isBlank()) {
            throw new IllegalArgumentException("OTP is required");
        }

        if (linkToken != null && linkToken.isBlank()) {
            throw new IllegalArgumentException(
                    "Verification token cannot be blank"
            );
        }
    }
}