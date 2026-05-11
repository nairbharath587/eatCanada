// --- Config for Client Email Notifications ---
// const CLIENTS_SHEET_NAME = 'Clients';
// const SCHEDULES_SHEET_NAME = 'Sites';
const SENDER_NAME = 'Food Distribution Program'; // Customize as needed

/**
 * Checks if a client is completely registered.
 * A client is considered complete when they have all required fields filled.
 */
function isClientCompletelyRegistered(clientRecord) {
    const requiredFields = [
        'CLIENT_NUMBER',
        'LAST',
        'FIRST',
        'FOOD_DISTRIBUTION_SITE',
        'EMAIL',
        'STATUS'
    ];

    for (const field of requiredFields) {
        const value = clientRecord[field];
        if (value === null || value === undefined || String(value).trim() === '') {
            return false;
        }
    }

    // Check if status is Active
    if (String(clientRecord['STATUS']).trim().toLowerCase() !== 'active') {
        return false;
    }

    return true;
}

/**
 * Gets the Firestore document ID for the client's QR code.
 * IMPORTANT: This retrieves the AUTO-GENERATED Firestore Document ID from the 'qrcodes' collection.
 * It queries the collection where the field 'CLIENT_NUMBER' matches the given clientNumber.
 * The returned ID is the Firestore Document ID (e.g., '7f8a9d...'), NOT the CLIENT_NUMBER (e.g., '101').
 */
function getQrCodeDocId(clientNumber) {
    try {
        const props = PropertiesService.getScriptProperties();
        const projectId = props.getProperty('FIRESTORE_PROJECT_ID') || 'eatcanada-b72a6'; // Fallback to default if not set
        const token = ScriptApp.getOAuthToken();

        Logger.log(`Looking up QR code doc ID for Client Number: ${clientNumber}`);

        const url = `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents:runQuery`;
        // Query qrcodes collection where CLIENT_NUMBER == clientNumber
        const body = {
            structuredQuery: {
                from: [{ collectionId: 'qrcodes' }],
                where: {
                    fieldFilter: {
                        field: { fieldPath: 'clientNumber' },
                        op: "EQUAL",
                        value: { integerValue: String(clientNumber) }
                    }
                },
                limit: 1
            }
        };

        const resp = UrlFetchApp.fetch(url, {
            method: 'post',
            contentType: 'application/json',
            headers: { Authorization: 'Bearer ' + token },
            muteHttpExceptions: true,
            payload: JSON.stringify(body)
        });

        const code = resp.getResponseCode();
        if (code >= 200 && code < 300) {
            const results = JSON.parse(resp.getContentText());
            if (results && results.length > 0 && results[0].document) {
                // Extract doc ID from name: projects/.../documents/qrcodes/{docId}
                const parts = results[0].document.name.split('/');
                const docId = parts[parts.length - 1];
                Logger.log(`Found QR Code Document ID: ${docId} for Client Number: ${clientNumber}`);
                return docId;
            }
        }
        Logger.log(`QR code doc not found for client ${clientNumber}`);
        return null;
    } catch (e) {
        Logger.log('Error getting QR code doc ID: ' + e);
        return null;
    }
}

/**
 * Generates a QR code image blob using a public API.
 */
function generateQrCodeImage(data) {
    try {
        // Using goqr.me API (free for commercial use)
        const url = `https://api.qrserver.com/v1/create-qr-code/?size=200x200&data=${encodeURIComponent(data)}`;
        const resp = UrlFetchApp.fetch(url);
        if (resp.getResponseCode() === 200) {
            return resp.getBlob().setName('qrcode.png');
        }
        Logger.log('Failed to generate QR code image');
        return null;
    } catch (e) {
        Logger.log('Error generating QR code image: ' + e);
        return null;
    }
}

/**
 * Gets the schedule information for a given site from the Schedules sheet.
 */
function getSiteSchedule(siteName) {
    try {
        const ss = SpreadsheetApp.getActiveSpreadsheet();
        const schedulesSheet = ss.getSheetByName(SCHEDULES_SHEET_NAME);

        if (!schedulesSheet) {
            Logger.log('Schedules sheet not found');
            return null;
        }

        const lastRow = schedulesSheet.getLastRow();
        const lastCol = schedulesSheet.getLastColumn();

        if (lastRow < 2) {
            Logger.log('No schedule data found');
            return null;
        }

        // Get headers and data
        const headers = schedulesSheet.getRange(1, 1, 1, lastCol).getValues()[0];
        const data = schedulesSheet.getRange(2, 1, lastRow - 1, lastCol).getValues();

        // Find the site row
        const siteColIndex = headers.findIndex(h => String(h || '').trim().toLowerCase() === 'site');
        const siteIdColIndex = headers.findIndex(h => String(h || '').trim().toLowerCase() === 'site_id');

        if (siteColIndex === -1) {
            Logger.log('SITE column not found in Sites sheet');
            return null;
        }

        // Search for the site (case-insensitive, trimmed)
        const normalizedInput = String(siteName).trim().toLowerCase();

        for (let i = 0; i < data.length; i++) {
            const rowSiteName = String(data[i][siteColIndex] || '').trim().toLowerCase();
            const rowSiteId = siteIdColIndex !== -1 ? String(data[i][siteIdColIndex] || '').trim().toLowerCase() : '';

            if (rowSiteId === normalizedInput || rowSiteName === normalizedInput) {
                // Build schedule object
                const schedule = {};
                for (let j = 0; j < headers.length; j++) {
                    const headerName = String(headers[j] || '').trim();
                    schedule[headerName] = data[i][j];
                }
                return schedule;
            }
        }

        Logger.log(`Site not found in Sites: ${siteName}`);
        return null;
    } catch (e) {
        Logger.log('Error getting site schedule: ' + e);
        return null;
    }
}

/**
 * Formats the schedule into a well-formatted HTML email body.
 */
function formatScheduleEmail(clientRecord, siteSchedule) {
    const firstName = clientRecord['FIRST'] || 'Valued Client';
    const lastName = clientRecord['LAST'] || '';
    const clientNumber = clientRecord['CLIENT_NUMBER'] || '';
    const siteName = siteSchedule['SITE'] || clientRecord['FOOD_DISTRIBUTION_SITE'] || '';
    const pickupTime = siteSchedule['PICKUP_TIME'] || 'TBD';
    const contactName = siteSchedule['CONTACT_NAME'] || '';
    const contactEmail = siteSchedule['CONTACT_EMAIL'] || '';
    const contactPhone = siteSchedule['CONTACT_PHONE'] || '';

    // Month names
    const months = [
        'January', 'February', 'March', 'April', 'May', 'June',
        'July', 'August', 'September', 'October', 'November', 'December'
    ];

    // Build monthly schedule table
    let scheduleRows = '';
    for (const month of months) {
        const pickupDates = siteSchedule[month];
        const datesDisplay = pickupDates ? String(pickupDates) : 'No pickup';
        scheduleRows += `
            <tr>
                <td style="padding: 12px; border-bottom: 1px solid #e0e0e0; font-weight: 500;">${month}</td>
                <td style="padding: 12px; border-bottom: 1px solid #e0e0e0;">${datesDisplay}</td>
            </tr>`;
    }

    // Build contact information
    let contactInfo = '';
    if (contactName || contactEmail || contactPhone) {
        contactInfo = `
            <div style="margin-top: 30px; padding: 20px; background-color: #f5f5f5; border-radius: 8px;">
                <h3 style="color: #2e7d32; margin-top: 0;">Site Contact Information</h3>
                ${contactName ? `<p style="margin: 8px 0;"><strong>Contact:</strong> ${contactName}</p>` : ''}
                ${contactEmail ? `<p style="margin: 8px 0;"><strong>Email:</strong> <a href="mailto:${contactEmail}" style="color: #2e7d32;">${contactEmail}</a></p>` : ''}
                ${contactPhone ? `<p style="margin: 8px 0;"><strong>Phone:</strong> ${contactPhone}</p>` : ''}
            </div>`;
    }

    // Build HTML email
    const htmlBody = `
<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
</head>
<body style="font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; line-height: 1.6; color: #333; max-width: 600px; margin: 0 auto; padding: 20px;">
    <div style="background: linear-gradient(135deg, #2e7d32 0%, #4caf50 100%); color: white; padding: 30px; border-radius: 10px 10px 0 0; text-align: center;">
        <h1 style="margin: 0; font-size: 28px;">Welcome to ${SENDER_NAME}!</h1>
    </div>
    
    <div style="background-color: white; padding: 30px; border: 1px solid #e0e0e0; border-top: none; border-radius: 0 0 10px 10px;">
        <p style="font-size: 16px; margin-top: 0;">Dear ${firstName} ${lastName},</p>
        
        <p style="font-size: 16px;">Thank you for registering with us! Your registration is now complete, and we're excited to serve you.</p>
        
        <div style="background-color: #e8f5e9; padding: 15px; border-left: 4px solid #4caf50; margin: 20px 0;">
            <p style="margin: 5px 0;"><strong>Client Number:</strong> ${clientNumber}</p>
            <p style="margin: 5px 0;"><strong>Distribution Site:</strong> ${siteName}</p>
            <p style="margin: 5px 0;"><strong>Pickup Time:</strong> ${pickupTime}</p>
        </div>
        
        <h2 style="color: #2e7d32; border-bottom: 2px solid #4caf50; padding-bottom: 10px; margin-top: 30px;">Your Pickup Schedule</h2>
        
        <p style="font-size: 14px; color: #666;">Below are the pickup dates for each month. The numbers represent the day(s) of the month when food distribution is available at your site.</p>
        
        <table style="width: 100%; border-collapse: collapse; margin: 20px 0; box-shadow: 0 2px 4px rgba(0,0,0,0.1);">
            <thead>
                <tr style="background-color: #2e7d32; color: white;">
                    <th style="padding: 12px; text-align: left; font-weight: 600;">Month</th>
                    <th style="padding: 12px; text-align: left; font-weight: 600;">Pickup Dates</th>
                </tr>
            </thead>
            <tbody>
                ${scheduleRows}
            </tbody>
        </table>
        
        ${contactInfo}
        
        <div style="margin-top: 30px; padding: 20px; background-color: #fff3e0; border-radius: 8px; border-left: 4px solid #ff9800;">
            <h3 style="color: #e65100; margin-top: 0;">Important Reminders</h3>
            <ul style="margin: 10px 0; padding-left: 20px;">
                <li>Please arrive during the designated pickup time</li>
                <li>Bring your Client Number (${clientNumber}) for identification</li>
                <li>If you cannot make a scheduled pickup, please contact the site in advance</li>
                <li>Pickup dates may be subject to change; check for updates regularly</li>
            </ul>
        </div>
        
        <p style="font-size: 16px; margin-top: 30px;">If you have any questions or need assistance, please don't hesitate to reach out to us.</p>
        
        <p style="font-size: 16px;">Thank you for being part of our community!</p>
        
        <p style="font-size: 16px; margin-bottom: 0;">Warm regards,<br><strong>${SENDER_NAME}</strong></p>
    </div>
    
    <div style="text-align: center; margin-top: 20px; padding: 20px; color: #666; font-size: 12px;">
        <p style="margin: 5px 0;">This is an automated message. Please do not reply to this email.</p>
        <p style="margin: 5px 0;">If you received this email in error, please disregard it.</p>
    </div>
</body>
</html>`;
    return htmlBody;
}

/**
 * Sends a welcome email with schedule to a newly registered client.
 */
function sendClientScheduleEmail(clientRecord) {
    try {
        const email = clientRecord['EMAIL'];
        if (!email || String(email).trim() === '') {
            Logger.log('No email address for client');
            return false;
        }

        const siteName = clientRecord['FOOD_DISTRIBUTION_SITE'];
        if (!siteName || String(siteName).trim() === '') {
            Logger.log('No site assigned for client');
            return false;
        }

        // Get site schedule
        const siteSchedule = getSiteSchedule(siteName);
        if (!siteSchedule) {
            Logger.log('Could not retrieve schedule for site: ' + siteName);
            return false;
        }

        // Get QR Code
        const clientNumber = clientRecord['CLIENT_NUMBER'];
        let qrCodeBlob = null;
        let qrCodeHtml = '';

        if (clientNumber) {
            const qrDocId = getQrCodeDocId(clientNumber);
            if (qrDocId) {
                qrCodeBlob = generateQrCodeImage(qrDocId);
                if (qrCodeBlob) {
                    qrCodeHtml = `
                        <div style="text-align: center; margin: 20px 0; padding: 20px; background-color: #ffffff; border: 1px dashed #ccc; border-radius: 8px;">
                            <p style="margin-top: 0; color: #666; font-size: 14px;">Your Personal QR Code</p>
                            <img src="cid:qrCodeImage" alt="QR Code" style="width: 150px; height: 150px;">
                            <p style="margin-bottom: 0; color: #999; font-size: 12px;">Scan this at the site for quick check-in</p>
                        </div>`;
                }
            }
        }

        // Format email
        // We need to inject the QR code HTML into the body
        let htmlBody = formatScheduleEmail(clientRecord, siteSchedule);

        // Insert QR code before the "Your Pickup Schedule" header
        if (qrCodeHtml) {
            const insertMarker = '<h2 style="color: #2e7d32; border-bottom: 2px solid #4caf50;';
            htmlBody = htmlBody.replace(insertMarker, qrCodeHtml + insertMarker);
        }

        const firstName = clientRecord['FIRST'] || 'Valued Client';
        const subject = `Welcome to ${SENDER_NAME} - Your Pickup Schedule`;

        // Prepare email options
        const emailOptions = {
            to: email,
            subject: subject,
            htmlBody: htmlBody,
            name: SENDER_NAME
        };

        // Add inline image if we have one
        if (qrCodeBlob) {
            emailOptions.inlineImages = {
                qrCodeImage: qrCodeBlob
            };
        }

        // Send email
        MailApp.sendEmail(emailOptions);

        Logger.log(`Schedule email sent successfully to ${email}`);
        return true;
    } catch (e) {
        Logger.log('Error sending schedule email: ' + e);
        return false;
    }
}

/**
 * Checks if an email has already been sent to this client.
 * Uses Script Properties to track sent emails.
 */
function hasEmailBeenSent(clientNumber) {
    try {
        const props = PropertiesService.getScriptProperties();
        const sentKey = `EMAIL_SENT_${clientNumber}`;
        const sent = props.getProperty(sentKey);
        return sent === 'true';
    } catch (e) {
        Logger.log('Error checking email status: ' + e);
        return false;
    }
}

/**
 * Marks that an email has been sent to this client.
 */
function markEmailAsSent(clientNumber) {
    try {
        const props = PropertiesService.getScriptProperties();
        const sentKey = `EMAIL_SENT_${clientNumber}`;
        props.setProperty(sentKey, 'true');
    } catch (e) {
        Logger.log('Error marking email as sent: ' + e);
    }
}

/**
 * Main handler to check and send email when client is completely registered.
 * This should be called from the onEditHandler in clientsToFirestore.js
 */
function checkAndSendClientEmail(clientRecord) {
    try {
        // Check if client is completely registered
        if (!isClientCompletelyRegistered(clientRecord)) {
            Logger.log('Client not completely registered yet');
            return;
        }

        const clientNumber = clientRecord['CLIENT_NUMBER'];

        // Check if we've already sent an email to this client
        if (hasEmailBeenSent(clientNumber)) {
            Logger.log(`Email already sent to client ${clientNumber}`);
            return;
        }

        // Send the email
        const success = sendClientScheduleEmail(clientRecord);

        if (success) {
            // Mark as sent so we don't send again
            markEmailAsSent(clientNumber);
            Logger.log(`Successfully sent schedule email to client ${clientNumber}`);
        }
    } catch (e) {
        Logger.log('Error in checkAndSendClientEmail: ' + e);
    }
}

/**
 * Manual function to send email to a specific client by CLIENT_NUMBER.
 * Useful for testing or resending emails.
 */
function sendEmailToClient(clientNumber) {
    try {
        const ss = SpreadsheetApp.getActiveSpreadsheet();
        const clientsSheet = ss.getSheetByName(CLIENTS_SHEET_NAME);

        if (!clientsSheet) {
            Logger.log('Clients sheet not found');
            return;
        }

        const lastRow = clientsSheet.getLastRow();
        const lastCol = clientsSheet.getLastColumn();

        if (lastRow < 2) {
            Logger.log('No clients found');
            return;
        }

        // Get headers and data
        const headers = clientsSheet.getRange(1, 1, 1, lastCol).getValues()[0];
        const data = clientsSheet.getRange(2, 1, lastRow - 1, lastCol).getValues();

        // Find CLIENT_NUMBER column
        const clientNumCol = headers.findIndex(h => String(h || '').trim().toLowerCase() === 'client_number');

        if (clientNumCol === -1) {
            Logger.log('CLIENT_NUMBER column not found');
            return;
        }

        // Find the client row
        for (let i = 0; i < data.length; i++) {
            if (String(data[i][clientNumCol]) === String(clientNumber)) {
                // Build client record
                const clientRecord = {};
                for (let j = 0; j < headers.length; j++) {
                    const headerName = String(headers[j] || '').trim();
                    clientRecord[headerName] = data[i][j];
                }

                // Send email (bypass the "already sent" check)
                sendClientScheduleEmail(clientRecord);
                return;
            }
        }

        Logger.log(`Client ${clientNumber} not found`);
    } catch (e) {
        Logger.log('Error in sendEmailToClient: ' + e);
    }
}

/**
 * Test function to preview the email HTML for a specific client.
 */
function previewEmailForClient(clientNumber) {
    try {
        const ss = SpreadsheetApp.getActiveSpreadsheet();
        const clientsSheet = ss.getSheetByName(CLIENTS_SHEET_NAME);

        if (!clientsSheet) {
            Logger.log('Clients sheet not found');
            return;
        }

        const lastRow = clientsSheet.getLastRow();
        const lastCol = clientsSheet.getLastColumn();

        // Get headers and data
        const headers = clientsSheet.getRange(1, 1, 1, lastCol).getValues()[0];
        const data = clientsSheet.getRange(2, 1, lastRow - 1, lastCol).getValues();

        // Find CLIENT_NUMBER column
        const clientNumCol = headers.findIndex(h => String(h || '').trim().toLowerCase() === 'client_number');

        // Find the client row
        for (let i = 0; i < data.length; i++) {
            if (String(data[i][clientNumCol]) === String(clientNumber)) {
                // Build client record
                const clientRecord = {};
                for (let j = 0; j < headers.length; j++) {
                    const headerName = String(headers[j] || '').trim();
                    clientRecord[headerName] = data[i][j];
                }

                const siteName = clientRecord['FOOD_DISTRIBUTION_SITE'];
                const siteSchedule = getSiteSchedule(siteName);

                if (siteSchedule) {
                    const html = formatScheduleEmail(clientRecord, siteSchedule);
                    Logger.log(html);
                    return html;
                }
            }
        }
    } catch (e) {
        Logger.log('Error in previewEmailForClient: ' + e);
    }
}

/**
 * DEBUGGING FUNCTION: Resets the email sent status for a specific client.
 * This allows you to resend emails to a client for testing purposes.
 * @param {number|string} clientNumber - The CLIENT_NUMBER to reset
 */
function resetEmailStatus(clientNumber) {
    try {
        const props = PropertiesService.getScriptProperties();
        const sentKey = `EMAIL_SENT_${clientNumber}`;
        props.deleteProperty(sentKey);
        Logger.log(`Reset email status for client ${clientNumber}`);
        return true;
    } catch (e) {
        Logger.log('Error resetting email status: ' + e);
        return false;
    }
}

/**
 * DEBUGGING FUNCTION: Clears ALL email sent flags.
 * Use this to reset the entire email tracking system for testing.
 * WARNING: This will allow emails to be resent to ALL clients.
 */
function resetAllEmailSentFlags() {
    try {
        const props = PropertiesService.getScriptProperties();
        const allProps = props.getProperties();
        let count = 0;

        // Find and delete all EMAIL_SENT_* properties
        for (const key in allProps) {
            if (key.startsWith('EMAIL_SENT_')) {
                props.deleteProperty(key);
                count++;
            }
        }

        Logger.log(`Cleared ${count} email sent flags`);
        return count;
    } catch (e) {
        Logger.log('Error clearing all email flags: ' + e);
        return 0;
    }
}
