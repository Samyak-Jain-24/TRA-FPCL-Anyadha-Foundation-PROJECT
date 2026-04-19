/**
 * Firebase Cloud Functions for TRA FPCL FCM Notifications
 * Handles sending push notifications using FCM HTTP v1 API
 */

import {onCall} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import twilio from "twilio";
import nodemailer from "nodemailer";
import {readFile} from "fs/promises";
import {isAbsolute, resolve} from "path";

admin.initializeApp();

const normalizePhoneToE164 = (phone: string): string => {
  const trimmed = phone.trim();
  if (!trimmed) {
    return "";
  }

  const hasPlusPrefix = trimmed.startsWith("+");
  const digitsOnly = trimmed.replace(/\D/g, "");

  if (!digitsOnly) {
    return "";
  }

  if (hasPlusPrefix) {
    return `+${digitsOnly}`;
  }

  if (digitsOnly.length === 10) {
    return `+91${digitsOnly}`;
  }

  if (digitsOnly.length === 12 && digitsOnly.startsWith("91")) {
    return `+${digitsOnly}`;
  }

  return `+${digitsOnly}`;
};

const normalizeEmail = (email: string): string => email.trim().toLowerCase();

const isValidEmail = (email: string): boolean => {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email);
};

const sendViaAndroidSmsGateway = async ({
  gatewayUrl,
  apiKey,
  toPhone,
  smsBody,
}: {
  gatewayUrl: string;
  apiKey?: string;
  toPhone: string;
  smsBody: string;
}) => {
  const headers: Record<string, string> = {
    "Content-Type": "application/json",
  };

  if (apiKey) {
    headers.Authorization = `Bearer ${apiKey}`;
    headers["x-api-key"] = apiKey;
  }

  const response = await fetch(gatewayUrl, {
    method: "POST",
    headers,
    body: JSON.stringify({
      to: toPhone,
      phone: toPhone,
      message: smsBody,
      body: smsBody,
    }),
  });

  const responseText = await response.text();
  if (!response.ok) {
    throw new Error(
      `Gateway request failed with status ${response.status}: ${responseText}`,
    );
  }

  return responseText;
};

// ============================================================
// Send Chat Message Notification
// ============================================================
export const sendChatNotification = onCall(
  {invoker: "public"},
  async (request) => {
    const {fcmToken, senderName, message, conversationId} = request.data;

    // Validate input
    if (!fcmToken || !senderName || !message || !conversationId) {
      throw new Error("Missing required parameters");
    }

    logger.info("Sending chat notification", {senderName, conversationId});

    try {
      const payload = {
        token: fcmToken,
        notification: {
          title: senderName,
          body: message,
        },
        data: {
          type: "chat_message",
          conversation_id: conversationId,
          sender_name: senderName,
        },
        android: {
          priority: "high" as const,
          notification: {
            channelId: "high_importance_channel",
            sound: "default",
          },
        },
      };

      const response = await admin.messaging().send(payload);
      logger.info("Chat notification sent successfully", {messageId: response});
      return {success: true, messageId: response};
    } catch (error) {
      logger.error("Error sending chat notification:", error);
      throw new Error("Failed to send notification");
    }
  }
);

// ============================================================
// Send Advisory Request Notification to Multiple SMEs
// ============================================================
export const sendAdvisoryNotification = onCall(async (request) => {
  const {smeTokens, raeName, topic, conversationId, district} = request.data;

  if (!smeTokens || !Array.isArray(smeTokens) || smeTokens.length === 0) {
    throw new Error("Missing or invalid SME tokens");
  }

  logger.info("Sending advisory notifications", {
    raeName,
    smeCount: smeTokens.length,
    district,
  });

  try {
    const messages = smeTokens.map((token: string) => ({
      token,
      notification: {
        title: "New Advisory Request 🔔",
        body: `${raeName} needs help: ${topic}`,
      },
      data: {
        type: "advisory_request",
        conversation_id: conversationId,
        rae_name: raeName,
        district: district || "",
      },
      android: {
        priority: "high" as const,
        notification: {
          channelId: "high_importance_channel",
          sound: "default",
        },
      },
    }));

    const response = await admin.messaging().sendEach(messages);

    logger.info("Advisory notifications sent", {
      successCount: response.successCount,
      failureCount: response.failureCount,
    });

    return {
      success: true,
      successCount: response.successCount,
      failureCount: response.failureCount,
    };
  } catch (error) {
    logger.error("Error sending advisory notifications:", error);
    throw new Error("Failed to send notifications");
  }
});

// ============================================================
// Send Advisory Accepted Notification
// ============================================================
export const sendAdvisoryAcceptedNotification = onCall(async (request) => {
  const {fcmToken, smeName, conversationId} = request.data;

  if (!fcmToken || !smeName || !conversationId) {
    throw new Error("Missing required parameters");
  }

  logger.info("Sending advisory accepted notification", {smeName});

  try {
    const payload = {
      token: fcmToken,
      notification: {
        title: "Advisory Request Accepted! ✅",
        body: `${smeName} has accepted your request and is ready to help.`,
      },
      data: {
        type: "advisory_accepted",
        conversation_id: conversationId,
        sme_name: smeName,
      },
      android: {
        priority: "high" as const,
        notification: {
          channelId: "high_importance_channel",
          sound: "default",
        },
      },
    };

    const response = await admin.messaging().send(payload);
    logger.info("Advisory accepted notification sent", {messageId: response});
    return {success: true, messageId: response};
  } catch (error) {
    logger.error("Error sending advisory accepted notification:", error);
    throw new Error("Failed to send notification");
  }
});

// ============================================================
// Send Order Dispatch Notification
// ============================================================
export const sendOrderNotification = onCall(async (request) => {
  const {fcmToken, orderId, productName} = request.data;

  if (!fcmToken || !orderId || !productName) {
    throw new Error("Missing required parameters");
  }

  logger.info("Sending order dispatch notification", {orderId, productName});

  try {
    const payload = {
      token: fcmToken,
      notification: {
        title: "Order Dispatched! 📦",
        body: `Your order for ${productName} has been dispatched.`,
      },
      data: {
        type: "order_dispatched",
        order_id: orderId,
      },
      android: {
        priority: "high" as const,
        notification: {
          channelId: "high_importance_channel",
          sound: "default",
        },
      },
    };

    const response = await admin.messaging().send(payload);
    logger.info("Order notification sent successfully", {messageId: response});
    return {success: true, messageId: response};
  } catch (error) {
    logger.error("Error sending order notification:", error);
    throw new Error("Failed to send notification");
  }
});

// ============================================================
// Send RAE Onboarding Notification
// Email (SMTP) is used when raeEmail is provided, otherwise SMS fallback.
// ============================================================
export const sendRaeOnboardingSms = onCall(async (request) => {
  const {raePhone, raeEmail, raeName, smeName, district} = request.data ?? {};

  if (!raeName || !smeName) {
    throw new Error("Missing required parameters");
  }

  const districtText = String(district ?? "").trim();
  const districtSuffix = districtText ? ` in ${districtText}` : "";

  const rawEmail = String(raeEmail ?? "").trim();
  if (rawEmail) {
    const toEmail = normalizeEmail(rawEmail);
    if (!isValidEmail(toEmail)) {
      throw new Error("Invalid recipient email address");
    }

    const apkAttachmentUrl =
      process.env.RAE_APP_APK_ATTACHMENT_URL?.trim() ?? "";
    const apkLocalPath = process.env.RAE_APP_APK_LOCAL_PATH?.trim() ?? "";

    const smtpHost = process.env.SMTP_HOST?.trim();
    const smtpPortRaw = process.env.SMTP_PORT?.trim() ?? "587";
    const smtpPort = Number(smtpPortRaw);
    const smtpUser = process.env.SMTP_USER?.trim();
    const smtpPass =
      process.env.SMTP_PASS?.trim().replace(/\s+/g, "") ?? "";
    const smtpFromEmail = process.env.SMTP_FROM_EMAIL?.trim();

    if (!smtpHost || !Number.isFinite(smtpPort) || !smtpUser || !smtpPass) {
      logger.error("Missing SMTP configuration for onboarding email", {
        hasSmtpHost: Boolean(smtpHost),
        hasSmtpPort: Number.isFinite(smtpPort),
        hasSmtpUser: Boolean(smtpUser),
        hasSmtpPass: Boolean(smtpPass),
      });
      throw new Error("Email service is not configured");
    }

    if (!apkAttachmentUrl && !apkLocalPath) {
      logger.error("Missing APK attachment configuration", {
        hasApkAttachmentUrl: false,
        hasApkLocalPath: false,
      });
      throw new Error("APK attachment is not configured");
    }

    const textBody =
      `Hi ${raeName}, you have been onboarded as an RAE by ` +
      `${smeName}${districtSuffix}. Use your registered phone number ` +
      "to sign in to the TRA FPCL app and activate your account.";

    const htmlBody =
      `<p>Hi ${raeName},</p>` +
      `<p>You have been onboarded as an RAE by <strong>${smeName}</strong>` +
      `${districtSuffix}.</p>` +
      "<p>Use your registered phone number to sign in " +
      "to the TRA FPCL app and activate your account.</p>";

    logger.info("Sending RAE onboarding email", {
      smeName,
      raeName,
      toEmail,
    });

    try {
      const emailAttachments: Array<{
        filename: string;
        content: Buffer;
        contentType: string;
      }> = [];

      if (apkAttachmentUrl) {
        const apkResponse = await fetch(apkAttachmentUrl);
        if (!apkResponse.ok) {
          throw new Error(
            `Failed to download APK attachment: ${apkResponse.status}`,
          );
        }

        const apkBytes = Buffer.from(await apkResponse.arrayBuffer());
        emailAttachments.push({
          filename: "TRA-FPCL.apk",
          content: apkBytes,
          contentType: "application/vnd.android.package-archive",
        });
      } else {
        let resolvedApkPath = apkLocalPath;
        if (!isAbsolute(apkLocalPath)) {
          resolvedApkPath = resolve(process.cwd(), apkLocalPath);
        }
        const apkBytes = await readFile(resolvedApkPath);
        emailAttachments.push({
          filename: "TRA-FPCL.apk",
          content: apkBytes,
          contentType: "application/vnd.android.package-archive",
        });
      }

      const transporter = nodemailer.createTransport({
        host: smtpHost,
        port: smtpPort,
        secure: smtpPort === 465,
        auth: {
          user: smtpUser,
          pass: smtpPass,
        },
      });

      const info = await transporter.sendMail({
        from: smtpFromEmail || smtpUser,
        to: toEmail,
        subject: "RAE Onboarding - TRA FPCL",
        text: textBody,
        html: htmlBody,
        attachments:
          emailAttachments.length > 0 ? emailAttachments : undefined,
      });

      logger.info("RAE onboarding email sent", {
        toEmail,
        messageId: info.messageId,
      });

      return {
        success: true,
        messageId: info.messageId,
        provider: "smtp",
      };
    } catch (error) {
      const emailError = error as {message?: string};
      logger.error("Error sending RAE onboarding email", {
        toEmail,
        message: emailError.message,
      });
      throw new Error("Failed to send onboarding email");
    }
  }

  if (!raePhone) {
    throw new Error("Missing recipient phone number");
  }

  const androidGatewayUrl =
    process.env.ANDROID_SMS_GATEWAY_URL?.trim() ?? "";
  const androidGatewayApiKey =
    process.env.ANDROID_SMS_GATEWAY_API_KEY?.trim() ?? "";

  const twilioAccountSid = process.env.TWILIO_ACCOUNT_SID;
  const twilioAuthToken = process.env.TWILIO_AUTH_TOKEN;
  const twilioMessagingServiceSid =
    process.env.TWILIO_MESSAGING_SERVICE_SID;
  const twilioFromNumber = process.env.TWILIO_FROM_NUMBER;

  const hasAndroidGateway = Boolean(androidGatewayUrl);
  const hasTwilioConfig = Boolean(
    twilioAccountSid &&
      twilioAuthToken &&
      (twilioMessagingServiceSid || twilioFromNumber),
  );

  if (!hasAndroidGateway && !hasTwilioConfig) {
    logger.error("Missing SMS configuration for onboarding SMS", {
      hasAndroidGateway,
      hasTwilioConfig,
    });
    throw new Error("SMS service is not configured");
  }

  const toPhone = normalizePhoneToE164(String(raePhone));
  if (!toPhone) {
    throw new Error("Invalid recipient phone number");
  }

  const smsBody =
    `Hi ${raeName}, you have been onboarded as an RAE by ` +
    `${smeName}${districtSuffix}. Use this phone number to sign in ` +
    "to the TRA FPCL app and activate your account.";

  logger.info("Sending RAE onboarding SMS", {
    smeName,
    raeName,
    toPhone,
    provider: hasAndroidGateway ? "android_gateway" : "twilio",
  });

  try {
    if (hasAndroidGateway) {
      const gatewayResponse = await sendViaAndroidSmsGateway({
        gatewayUrl: androidGatewayUrl,
        apiKey: androidGatewayApiKey || undefined,
        toPhone,
        smsBody,
      });

      logger.info("RAE onboarding SMS sent via Android gateway", {
        toPhone,
      });

      return {
        success: true,
        provider: "android_gateway",
        gatewayResponse,
      };
    }

    const twilioClient = twilio(twilioAccountSid, twilioAuthToken);
    const messagePayload = twilioMessagingServiceSid ? {
      to: toPhone,
      messagingServiceSid: twilioMessagingServiceSid,
      body: smsBody,
    } : {
      to: toPhone,
      from: twilioFromNumber,
      body: smsBody,
    };

    const response = await twilioClient.messages.create(messagePayload);

    logger.info("RAE onboarding SMS sent", {sid: response.sid, toPhone});
    return {success: true, sid: response.sid, provider: "twilio"};
  } catch (error) {
    const twilioError = error as {
      code?: number;
      status?: number;
      message?: string;
      moreInfo?: string;
    };

    logger.error("Error sending RAE onboarding SMS", {
      code: twilioError.code,
      status: twilioError.status,
      message: twilioError.message,
      moreInfo: twilioError.moreInfo,
      toPhone,
      hasAndroidGateway,
      hasMessagingServiceSid: Boolean(twilioMessagingServiceSid),
      hasFromNumber: Boolean(twilioFromNumber),
    });

    if (hasAndroidGateway) {
      throw new Error(
        "Android SMS gateway failed. Check ANDROID_SMS_GATEWAY_URL/API_KEY " +
        "and your gateway logs.",
      );
    }

    // Twilio 21659 = invalid sender for destination country / sender mismatch.
    if (twilioError.code === 21659 && !twilioMessagingServiceSid) {
      throw new Error(
        "SMS sender is invalid for destination. Configure " +
        "TWILIO_MESSAGING_SERVICE_SID with an approved Twilio sender " +
        "for this country.",
      );
    }

    throw new Error("Failed to send onboarding SMS");
  }
});
