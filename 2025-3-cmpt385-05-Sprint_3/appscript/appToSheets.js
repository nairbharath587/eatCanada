function doPost(e) {
    try {
        const data = JSON.parse(e.postData.contents);
        const clientNumber = data.clientNumber;
        const newStatus = data.status; // 'Active' or 'Inactive'

        if (!clientNumber || !newStatus) {
            return ContentService.createTextOutput(JSON.stringify({
                'status': 'error',
                'message': 'Missing clientNumber or status'
            })).setMimeType(ContentService.MimeType.JSON);
        }

        // 1. UPDATE GOOGLE SHEET
        const sheet = SpreadsheetApp.getActiveSpreadsheet().getSheetByName('Clients'); // CHANGE SHEET NAME IF NEEDED
        if (!sheet) {
            throw new Error("Sheet 'Clients' not found");
        }

        const headers = sheet.getRange(1, 1, 1, sheet.getLastColumn()).getValues()[0];
        const clientNumIndex = headers.indexOf('CLIENT_NUMBER');
        const statusIndex = headers.indexOf('STATUS');

        if (clientNumIndex === -1 || statusIndex === -1) {
            throw new Error("Could not find CLIENT_NUMBER or STATUS columns");
        }

        const dataRange = sheet.getRange(2, 1, sheet.getLastRow() - 1, sheet.getLastColumn());
        const values = dataRange.getValues();
        let rowToUpdate = -1;

        for (let i = 0; i < values.length; i++) {
            if (String(values[i][clientNumIndex]) === String(clientNumber)) {
                rowToUpdate = i + 2; // +2 because 0-indexed and header row
                break;
            }
        }

        if (rowToUpdate !== -1) {
            sheet.getRange(rowToUpdate, statusIndex + 1).setValue(newStatus);
        } else {
            throw new Error("Client not found in Sheet");
        }

        // 2. UPDATE FIRESTORE (Optional if you have a separate sync trigger, but recommended here)
        // Assumes you have the Firestore library configured with email/key/projectId
        // If not, you can comment this out and rely on your existing sync script IF it uses an installable onChange/onEdit trigger.

        const firestore = getFirestore(); // Helper function to get Firestore instance
        firestore.updateDocument('clients/' + clientNumber, {
            'STATUS': newStatus
        });

        return ContentService.createTextOutput(JSON.stringify({
            'status': 'success',
            'message': 'Updated ' + clientNumber + ' to ' + newStatus
        })).setMimeType(ContentService.MimeType.JSON);

    } catch (error) {
        return ContentService.createTextOutput(JSON.stringify({
            'status': 'error',
            'message': error.toString()
        })).setMimeType(ContentService.MimeType.JSON);
    }
}

// HELPER FOR FIRESTORE (You likely already have this in your other script)
function getFirestore() {
    const email = 'firebase-adminsdk-fbsvc@eatcanada-b72a6.iam.gserviceaccount.com'; // REPLACE WITH YOUR SERVICE ACCOUNT EMAIL
    const key = '-----BEGIN PRIVATE KEY-----\nMIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQC9zpFsMCu5pqg+\nE8XP2VgLGe+eFJF/7ipJs8PelHwOigavFhlm/GdNTFGkjHA/yfaBib4lR+pAUFQw\nczPyPG1E+qny6cIMk9j9VccsM7nqmd6oejkVohfSNpdEFEiOGBu11MHs7Lb9ml64\n2rTRipaytxLGuDHxVWWbxfozRYMGhxBy3cVFu0AYp34qnGt8CroRAP9tkyzxh4hJ\n8sjSqFZn6vmBCficf60bS/BkbWb9dD4BikXFHK7klhz+flSg5JxYYSJsWJmIAvHH\n/AE9nbmR81hHYZTRrIT8dTMpZSlWJg0w3eu9KT89yesDdyHORS+JY5tTOgItMF8e\nWQTxRHUNAgMBAAECggEACDjlldE0Y7NzgFTs8ccRiFGUTr3HW8pebJjr+D1oblzO\nU1FawlpWw0N2GfG3fxvpoMztvsGxxR11uC+VZX32odFWAV7c+ByDft3zZdfLyvzl\nZ1j8FhLSg1m4DcvvJLCoqqTPzcqnVq8UQV/AC3+8bXt+xbr+9txjLW9TGlt9hI/M\nGOnw4x21viz4DB4LQs5VKOUUumOG3GVrKgJthP1X5UHBhX1Yt9U4ZLtSQrmOvb4n\n3upWUltUPJ+8GStSnuokcBY/UmmkeCSaIuozjJe/A3sKxgv11fhrpY2NR8Hc4VSk\nXjsHlGM574v20osSxXufgzWr/Jbc+MKAO6edo/hUpQKBgQDyIvIim9cStuG/6WZN\nlS2g1W/MQUQEujlKVlDv89XM40318yVJS0V5x5bifu6irEAYgHOzayDUYHCzkzLw\nVqu943DNA62xh+PO8iWMROQ2QZUCZrwwhhDmqXXAZU9wwC94ZGkt/Xe5rKIOZISO\nfzCKYr5TkP4WIO5cSNQ4/EOpGwKBgQDIrJ1LGdTzaUhiFy7HWYJ6axECKsDXm9Kn\nr3+fwOXBGbM3YaFluGPuFClJlijhanYY9r6hzHG+7XhlR6NrTU8zMsfPLCo9l/dB\nLUZRu4+eQU39xVkGs9ME2lQ5v75gYSpG/b6cE6lghst95Nc5iXoW9r9Sjk7l3Cc6\n/19ZNGWk9wKBgQDmOZXylCx9zcd9+sTb1ZCp0ObY1eF/gTVB2ipgzH4nrqSMyyBT\nvS8U6FItjzUFFTRoV5IrMRvo8r2V8MrJPA9VoHC7bdjz6NoRBanv4fz/HYI540bh\n+EcPmmashWdwNDuuhAKByPPSZjM77hUfjA2yNsryl/UPQ0aAFns6p5kJqwKBgC/e\nRRMSEWMS3SpQ3168MkyjV4ZNznxf9ir7yRTBfczHJaHzTv2ls2iqNIMSJ6RFsfAY\ng7ayvvtNSCfYo9nHsjnDRjhcD6NrqZZJh3mdpQ+aAlGjjq3znUWOEwNHgtEYvG38\nv0gZxJB69vWL7e8SpSXvLAo0WguorU78dbEgt5JXAoGBAMvJZ/e9E+XGy0/tp7N6\n4ylyDVH70UmX38wAY6+m7h8TGReSS0Xilof3ikEwMjIqmidE090mEpxh7bk51Atr\nXyYs3uZ/FF5ac2YKHyxfLtlB1kfdTmTp0dGE1fVlRcY6g/hu54vod3UrW2pTteJo\nNI3iP8y8BIZCWrkxGGj1bIxv\n-----END PRIVATE KEY-----\n'; // REPLACE WITH YOUR PRIVATE KEY
    const projectId = 'eatcanada-b72a6'; // REPLACE WITH YOUR PROJECT ID

    return FirestoreApp.getFirestore(email, key, projectId);
}
