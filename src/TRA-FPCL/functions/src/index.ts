/**
 * Firebase Cloud Functions for TRA FPCL FCM Notifications
 * Handles sending push notifications using FCM HTTP v1 API
 */

import {onCall} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import twilio from "twilio";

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
// Send RAE Onboarding SMS
// ============================================================
export const sendRaeOnboardingSms = onCall(async (request) => {
  const {raePhone, raeName, smeName, district} = request.data ?? {};

  if (!raePhone || !raeName || !smeName) {
    throw new Error("Missing required parameters");
  }

  const twilioAccountSid = process.env.TWILIO_ACCOUNT_SID;
  const twilioAuthToken = process.env.TWILIO_AUTH_TOKEN;
  const twilioMessagingServiceSid =
    process.env.TWILIO_MESSAGING_SERVICE_SID;
  const twilioFromNumber = process.env.TWILIO_FROM_NUMBER;

  if (
    !twilioAccountSid ||
    !twilioAuthToken ||
    (!twilioMessagingServiceSid && !twilioFromNumber)
  ) {
    logger.error("Missing Twilio configuration for onboarding SMS");
    throw new Error("SMS service is not configured");
  }

  const toPhone = normalizePhoneToE164(String(raePhone));
  if (!toPhone) {
    throw new Error("Invalid recipient phone number");
  }

  const districtText = String(district ?? "").trim();
  const districtSuffix = districtText ? ` in ${districtText}` : "";
  const smsBody =
    `Hi ${raeName}, you have been onboarded as an RAE by ` +
    `${smeName}${districtSuffix}. Use this phone number to sign in ` +
    "to the TRA FPCL app and activate your account.";

  logger.info("Sending RAE onboarding SMS", {
    smeName,
    raeName,
    toPhone,
  });

  try {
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
    return {success: true, sid: response.sid};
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
      hasMessagingServiceSid: Boolean(twilioMessagingServiceSid),
      hasFromNumber: Boolean(twilioFromNumber),
    });

    // Twilio 21659 = invalid sender for destination country / sender mismatch.
    if (twilioError.code === 21659 && !twilioMessagingServiceSid) {
      throw new Error(
        "SMS sender is invalid for destination. Configure TWILIO_MESSAGING_SERVICE_SID with an approved Twilio sender for this country.",
      );
    }

    throw new Error("Failed to send onboarding SMS");
  }
});
