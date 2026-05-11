const FIRESTORE_PROJECT_ID = 'eatcanada-b72a6'; // replace as needed
const DEFAULT_COLLECTION = 'clients';
const KEY_FIELD = 'CLIENT_NUMBER'; // the sheet header / document field used to match
const TARGET_SHEET_NAME = 'Clients';
const ADMIN_EMAIL = 'daiwik.bhola@gmail.com'; // admin email for expiration notifications

/* ---------------------- Menu ---------------------- */
function onOpen() {
    SpreadsheetApp.getUi()
        .createMenu('Reverification')
        .addItem('Install Daily Reverification Trigger', 'installDailyTrigger')
        .addItem('Run Reverification Check Now', 'checkClientReverification')
        .addToUi();
}

/* ---------------------- Reverification Logic ---------------------- */

/**
 * Installs a daily trigger to run checkClientReverification.
 */
function installDailyTrigger() {
    const triggers = ScriptApp.getProjectTriggers();
    for (const t of triggers) {
        if (t.getHandlerFunction() === 'checkClientReverification') ScriptApp.deleteTrigger(t);
    }
    ScriptApp.newTrigger('checkClientReverification')
        .timeBased()
        .everyDays(1)
        .atHour(9) // Run around 9 AM
        .create();
    SpreadsheetApp.getUi().alert('Daily reverification trigger installed (9 AM).');
}

/**
 * Checks all clients for reverification dates.
 * - Warns if within 7 days.
 * - Sets to Inactive and notifies if expired.
 */
function checkClientReverification() {
    const props = PropertiesService.getScriptProperties();
    const projectId = props.getProperty('FIRESTORE_PROJECT_ID') || FIRESTORE_PROJECT_ID;
    const collection = props.getProperty('DEFAULT_COLLECTION') || DEFAULT_COLLECTION;
    const keyField = (props.getProperty('KEY_FIELD') || KEY_FIELD).trim();

    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const sheet = ss.getSheetByName(TARGET_SHEET_NAME);
    if (!sheet) {
        Logger.log('Target sheet not found: ' + TARGET_SHEET_NAME);
        return;
    }

    const lastRow = sheet.getLastRow();
    const lastCol = sheet.getLastColumn();
    if (lastRow < 2) return;

    const range = sheet.getRange(1, 1, lastRow, lastCol);
    const values = range.getValues();
    const headers = values[0].map(h => String(h || '').trim().toUpperCase());

    const statusIdx = headers.indexOf('STATUS');
    const reverifyIdx = headers.indexOf('END');
    const keyIdx = headers.indexOf(keyField.toUpperCase());
    const firstIdx = headers.indexOf('FIRST');
    const lastIdx = headers.indexOf('LAST');
    const emailIdx = headers.indexOf('EMAIL');

    if (statusIdx === -1 || reverifyIdx === -1 || keyIdx === -1) {
        Logger.log('Missing required columns: STATUS, END, or ' + keyField);
        return;
    }

    const today = new Date();
    today.setHours(0, 0, 0, 0); // normalize today

    // Iterate rows (skip header)
    for (let i = 1; i < values.length; i++) {
        const rowVal = values[i];
        const status = String(rowVal[statusIdx] || '').trim();
        const reverifyRaw = rowVal[reverifyIdx];
        const clientNum = rowVal[keyIdx];
        const firstName = firstIdx !== -1 ? rowVal[firstIdx] : 'Unknown';
        const lastName = lastIdx !== -1 ? rowVal[lastIdx] : 'Client';
        const clientEmail = emailIdx !== -1 ? rowVal[emailIdx] : '';

        // Skip if already inactive or no client number
        if (status.toLowerCase() !== 'active' || !clientNum) continue;

        if (!reverifyRaw || !(reverifyRaw instanceof Date)) {
            // Invalid date, skip
            continue;
        }

        const reverifyDate = new Date(reverifyRaw);
        reverifyDate.setHours(0, 0, 0, 0);

        // Calculate difference in days
        const diffTime = reverifyDate.getTime() - today.getTime();
        const diffDays = Math.ceil(diffTime / (1000 * 60 * 60 * 24));

        const clientData = {
            'FIRST': firstName,
            'LAST': lastName,
            'CLIENT_NUMBER': clientNum,
            'EMAIL': clientEmail
        };

        if (diffDays <= 0) {
            // EXPIRED
            Logger.log(`Client ${clientNum} expired on ${reverifyDate.toDateString()}. Setting to Inactive.`);

            // 1. Update Sheet
            sheet.getRange(i + 1, statusIdx + 1).setValue('Inactive');

            // 2. Update Firestore
            try {
                const docId = String(clientNum);
                updateDocument(projectId, collection, docId, { 'Status': 'Inactive' }, { keyField: keyField, checkExists: true });
            } catch (e) {
                Logger.log(`Failed to update Firestore for expired client ${clientNum}: ${e}`);
            }

            // 3. Notify Admin
            notifyAdminsOfExpiration(projectId, clientData, reverifyDate);

        } else if (diffDays <= 7) {
            // WARNING (Upcoming)
            Logger.log(`Client ${clientNum} reverification upcoming in ${diffDays} days.`);
            notifyAdminsOfUpcomingReverification(projectId, clientData, reverifyDate, diffDays);
        }
    }
}

function notifyAdminsOfExpiration(projectId, client, dateObj) {
    const title = 'Client Reverification Expired';
    const body = `Client ${client.FIRST} ${client.LAST} (${client.CLIENT_NUMBER}) expired on ${dateObj.toDateString()}. Status set to Inactive.`;
    const data = {
        clientId: String(client.CLIENT_NUMBER),
        type: 'reverification_expired'
    };
    notifyAdminsGeneric(projectId, title, body, data);

    // Send emails
    const emailSubject = 'Client Account Expired';
    const emailBody = createExpirationEmailHTML(client.FIRST, client.LAST, client.CLIENT_NUMBER, dateObj);

    // Send to admin
    sendExpirationEmail(ADMIN_EMAIL, emailSubject, emailBody);

    // Send to client if email exists
    if (client.EMAIL && String(client.EMAIL).trim() !== '') {
        sendExpirationEmail(client.EMAIL, emailSubject, emailBody);
    }
}

function notifyAdminsOfUpcomingReverification(projectId, client, dateObj, daysLeft) {
    const title = 'Upcoming Client Reverification';
    const body = `Client ${client.FIRST} ${client.LAST} (${client.CLIENT_NUMBER}) needs reverification in ${daysLeft} days (on ${dateObj.toDateString()}).`;
    const data = {
        clientId: String(client.CLIENT_NUMBER),
        type: 'reverification_upcoming'
    };
    notifyAdminsGeneric(projectId, title, body, data);

    // Send emails
    const emailSubject = 'Client Account Expiring Soon';
    const emailBody = createExpirationWarningEmailHTML(client.FIRST, client.LAST, client.CLIENT_NUMBER, dateObj, daysLeft);

    // Send to admin
    sendExpirationEmail(ADMIN_EMAIL, emailSubject, emailBody);

    // Send to client if email exists
    if (client.EMAIL && String(client.EMAIL).trim() !== '') {
        sendExpirationEmail(client.EMAIL, emailSubject, emailBody);
    }
}

function notifyAdminsGeneric(projectId, title, body, data) {
    try {
        const admins = getAdmins(projectId);
        for (const admin of admins) {
            if (!admin.document || !admin.document.name) continue;
            const adminId = decodeDocIdFromName(admin.document.name);
            sendNotificationToUser(projectId, adminId, title, body, data);
        }
    } catch (e) {
        Logger.log('Error sending generic admin notification: ' + e);
    }
}

/* ---------------------- Email Notification Helpers ---------------------- */
/**
 * Sends an email notification for client expiration events.
 * @param {string} recipientEmail - The email address to send to
 * @param {string} subject - Email subject line
 * @param {string} htmlBody - HTML content for the email body
 */
function sendExpirationEmail(recipientEmail, subject, htmlBody) {
    try {
        if (!recipientEmail || String(recipientEmail).trim() === '') {
            Logger.log('sendExpirationEmail: No recipient email provided, skipping.');
            return;
        }

        Logger.log(`Sending expiration email to: ${recipientEmail}`);

        MailApp.sendEmail({
            to: recipientEmail,
            subject: subject,
            htmlBody: htmlBody
        });

        Logger.log(`Email sent successfully to ${recipientEmail}`);
    } catch (e) {
        Logger.log(`Error sending email to ${recipientEmail}: ${e}`);
    }
}

/**
 * Creates HTML email body for expiration warning
 */
function createExpirationWarningEmailHTML(firstName, lastName, clientNumber, expiryDate, daysLeft) {
    return `
<!DOCTYPE html>
<html>
<head>
    <style>
        body { font-family: Arial, sans-serif; line-height: 1.6; color: #333; }
        .container { max-width: 600px; margin: 0 auto; padding: 20px; }
        .header { background-color: #ff9800; color: white; padding: 20px; text-align: center; border-radius: 5px 5px 0 0; }
        .content { background-color: #f9f9f9; padding: 20px; border: 1px solid #ddd; border-radius: 0 0 5px 5px; }
        .warning { background-color: #fff3cd; border-left: 4px solid #ff9800; padding: 15px; margin: 15px 0; }
        .footer { text-align: center; margin-top: 20px; font-size: 12px; color: #666; }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h2>Account Expiring Soon</h2>
        </div>
        <div class="content">
            <p>Dear ${firstName} ${lastName},</p>
            
            <div class="warning">
                <strong>⚠️ Your account is expiring in ${daysLeft} day(s)</strong>
            </div>
            
            <p><strong>Client Number:</strong> ${clientNumber}</p>
            <p><strong>Expiry Date:</strong> ${expiryDate.toDateString()}</p>
            
            <p>Please contact us to renew your account before it expires.</p>
            
            <p>If you have any questions, please don't hesitate to reach out.</p>
            
            <p>Best regards,<br>The Team</p>
        </div>
        <div class="footer">
            <p>This is an automated message. Please do not reply to this email.</p>
        </div>
    </div>
</body>
</html>
    `;
}

/**
 * Creates HTML email body for expiration notification
 */
function createExpirationEmailHTML(firstName, lastName, clientNumber, expiryDate) {
    return `
<!DOCTYPE html>
<html>
<head>
    <style>
        body { font-family: Arial, sans-serif; line-height: 1.6; color: #333; }
        .container { max-width: 600px; margin: 0 auto; padding: 20px; }
        .header { background-color: #d32f2f; color: white; padding: 20px; text-align: center; border-radius: 5px 5px 0 0; }
        .content { background-color: #f9f9f9; padding: 20px; border: 1px solid #ddd; border-radius: 0 0 5px 5px; }
        .alert { background-color: #f8d7da; border-left: 4px solid #d32f2f; padding: 15px; margin: 15px 0; }
        .footer { text-align: center; margin-top: 20px; font-size: 12px; color: #666; }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h2>Account Expired</h2>
        </div>
        <div class="content">
            <p>Dear ${firstName} ${lastName},</p>
            
            <div class="alert">
                <strong>❌ Your account has expired</strong>
            </div>
            
            <p><strong>Client Number:</strong> ${clientNumber}</p>
            <p><strong>Expiry Date:</strong> ${expiryDate.toDateString()}</p>
            <p><strong>Status:</strong> Inactive</p>
            
            <p>Your account has been set to Inactive. Please contact us to reactivate your account.</p>
            
            <p>If you have any questions, please don't hesitate to reach out.</p>
            
            <p>Best regards,<br>The Team</p>
        </div>
        <div class="footer">
            <p>This is an automated message. Please do not reply to this email.</p>
        </div>
    </div>
</body>
</html>
    `;
}

/* ---------------------- Shared Utilities (duplicated from clientsToFirestore.js) ---------------------- */

/**
 * Gets all users with role 'admin'.
 */
function getAdmins(projectId) {
    assertProjectId(projectId);
    const token = ScriptApp.getOAuthToken();
    const url = `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents:runQuery`;
    const body = {
        structuredQuery: {
            from: [{ collectionId: 'users' }],
            where: {
                fieldFilter: {
                    field: { fieldPath: 'role' },
                    op: "EQUAL",
                    value: { stringValue: 'admin' }
                }
            }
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
    const text = resp.getContentText();
    if (code < 200 || code >= 300) throw new Error(`getAdmins error ${code}: ${text}`);
    const arr = JSON.parse(text);
    return arr.filter(el => el.document);
}

/**
 * Creates a notification document in the 'notifications' collection.
 */
function sendNotificationToUser(projectId, userId, title, bodyContent, data) {
    const notificationRecord = {
        userId: userId,
        title: title,
        body: bodyContent,
        timestamp: new Date(),
        isRead: false
    };
    if (data) {
        notificationRecord.data = data;
    }
    createDocument(projectId, 'notifications', notificationRecord);
}

function assertProjectId(projectId) {
    if (!projectId) throw new Error('FIRESTORE_PROJECT_ID not configured. Run setConfig() or set the constant.');
}

function createDocument(projectId, collection, record) {
    assertProjectId(projectId);
    const token = ScriptApp.getOAuthToken();
    const url = `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents/${encodeURIComponent(collection)}`;
    const body = { fields: convertObjectToFirestoreFields(record) };
    const resp = UrlFetchApp.fetch(url, {
        method: 'post',
        contentType: 'application/json',
        headers: { Authorization: 'Bearer ' + token },
        muteHttpExceptions: true,
        payload: JSON.stringify(body)
    });
    const code = resp.getResponseCode();
    const text = resp.getContentText();
    if (code < 200 || code >= 300) throw new Error(`createDocument error ${code}: ${text}`);
    return JSON.parse(text);
}

function updateDocument(projectId, collection, docId, record, opts) {
    assertProjectId(projectId);
    const keyField = (opts && opts.keyField) ? opts.keyField : KEY_FIELD;
    const plain = {};
    const maskParts = [];
    for (const k of Object.keys(record)) {
        if (String(k).trim() === String(keyField).trim()) continue;
        const v = record[k];
        if (v === null || v === undefined || (typeof v === 'string' && v.trim() === '')) continue;
        plain[k] = v;
        maskParts.push('updateMask.fieldPaths=' + encodeURIComponent(k));
    }
    if (Object.keys(plain).length === 0) return { message: 'No updatable fields; skipped' };
    const token = ScriptApp.getOAuthToken();
    const docPath = `projects/${projectId}/databases/(default)/documents/${encodeURIComponent(collection)}/${encodeURIComponent(docId)}`;
    let url = `https://firestore.googleapis.com/v1/${docPath}?${maskParts.join('&')}`;
    if (opts && opts.checkExists) {
        url += '&currentDocument.exists=true';
    }
    const body = { fields: convertObjectToFirestoreFields(plain) };
    const resp = UrlFetchApp.fetch(url, {
        method: 'patch',
        contentType: 'application/json',
        headers: { Authorization: 'Bearer ' + token },
        muteHttpExceptions: true,
        payload: JSON.stringify(body)
    });
    const code = resp.getResponseCode();
    const text = resp.getContentText();
    if (code < 200 || code >= 300) throw new Error(`updateDocument error ${code}: ${text}`);
    return JSON.parse(text);
}

function convertObjectToFirestoreFields(obj) {
    const fields = {};
    if (!obj || typeof obj !== 'object') return fields;
    for (const k of Object.keys(obj)) fields[k] = convertValueToFirestore(obj[k]);
    return fields;
}

function convertValueToFirestore(value) {
    if (value === null || value === undefined || value === '') return { nullValue: null };
    if (typeof value === 'boolean') return { booleanValue: value };
    if (typeof value === 'number') return Number.isInteger(value) ? { integerValue: String(value) } : { doubleValue: value };
    if (Object.prototype.toString.call(value) === '[object Date]') return { timestampValue: value.toISOString() };
    if (Array.isArray(value)) return { arrayValue: { values: value.map(v => convertValueToFirestore(v)) } };
    if (typeof value === 'object') return { mapValue: { fields: convertObjectToFirestoreFields(value) } };
    return { stringValue: String(value) };
}

function decodeDocIdFromName(fullName) {
    const parts = fullName.split('/');
    return parts[parts.length - 1];
}
