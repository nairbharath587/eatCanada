// --- Config for Schedules sync ---
const SCHEDULES_SHEET_NAME = 'Sites';
const SCHEDULES_COLLECTION = 'schedules'; // Firestore collection where schedule rows will be stored

/**
 * Installable trigger installer for Schedules sheet (no UI calls).
 */
function installSchedulesTrigger() {
    const triggers = ScriptApp.getProjectTriggers();
    for (const t of triggers) {
        if (t.getHandlerFunction() === 'onEditHandlerSchedules') ScriptApp.deleteTrigger(t);
    }
    ScriptApp.newTrigger('onEditHandlerSchedules').forSpreadsheet(SpreadsheetApp.getActive()).onEdit().create();
    Logger.log('Schedules onEdit trigger installed.');
}

/**
 * onEdit handler for the Schedules sheet.
 * - Reads header row for field names
 * - Auto-increments SITE_ID if blank (writes it back into the sheet)
 * - Saves the row to Firestore using SITE_ID as the document id
 */
function onEditHandlerSchedules(e) {
    try {
        const range = e.range;
        const sheet = range.getSheet();
        if (!sheet) return;

        // Only act on the Schedules sheet
        if (String(sheet.getName()).trim().toLowerCase() !== String(SCHEDULES_SHEET_NAME).trim().toLowerCase()) return;

        const row = range.getRow();
        if (row === 1) return; // skip header row edits

        const lastCol = sheet.getLastColumn();
        const lastRow = sheet.getLastRow();
        const rawHeaders = sheet.getRange(1, 1, 1, lastCol).getValues()[0];
        const headers = rawHeaders.map(h => String(h || '').trim());
        const values = sheet.getRange(row, 1, 1, lastCol).getValues()[0];

        // Build record object keyed by header names
        const record = {};
        for (let i = 0; i < headers.length; i++) {
            const k = headers[i] || ('col' + (i + 1));
            record[k] = (values[i] === '' ? null : values[i]);
        }

        // Find SITE_ID column index (case-insensitive)
        const siteIdHeader = headers.find(h => String(h || '').trim().toLowerCase() === 'site_id');
        let siteIdIndex = -1;
        if (siteIdHeader) siteIdIndex = headers.indexOf(siteIdHeader);

        // If SITE_ID column exists, and this row's SITE_ID is empty => auto-increment it
        if (siteIdIndex !== -1) {
            let siteIdVal = values[siteIdIndex];
            if (siteIdVal === '' || siteIdVal === null || siteIdVal === undefined) {
                // Read all values in that column (excluding header) and find max numeric id
                const colValues = sheet.getRange(2, siteIdIndex + 1, Math.max(0, lastRow - 1)).getValues();
                let maxId = 0;
                for (const v of colValues) {
                    const num = parseInt(v[0], 10);
                    if (!isNaN(num)) maxId = Math.max(maxId, num);
                }
                const newId = maxId + 1;
                // Write newId back into the sheet for this row
                sheet.getRange(row, siteIdIndex + 1).setValue(newId);
                // Update record to include the new SITE_ID
                record[headers[siteIdIndex]] = newId;
                siteIdVal = newId;
            } else {
                // normalize existing value to string/number as needed
                record[headers[siteIdIndex]] = siteIdVal;
            }
        }

        // Ensure we have projectId and collection
        const props = PropertiesService.getScriptProperties();
        const projectId = props.getProperty('FIRESTORE_PROJECT_ID') || FIRESTORE_PROJECT_ID;
        const collection = props.getProperty('SCHEDULES_COLLECTION') || SCHEDULES_COLLECTION;

        if (!projectId) {
            Logger.log('FIRESTORE_PROJECT_ID missing - run setConfig or set the constant.');
            return;
        }

        // If SITE_ID exists, use it as the document id; otherwise create with auto-generated id
        if (siteIdIndex !== -1 && record[headers[siteIdIndex]] != null && String(record[headers[siteIdIndex]]).trim() !== '') {
            const docId = String(record[headers[siteIdIndex]]);
            // Use createDocumentWithId to write with this doc id (this will upsert/replace as in your existing helper)
            const res = createDocumentWithId(projectId, collection, docId, record);
            Logger.log('Schedules createWithId result: %s', JSON.stringify(res));
        } else {
            // No SITE_ID column or missing value (shouldn't happen because we auto-filled above) - use auto ID
            const res = createDocument(projectId, collection, record);
            Logger.log('Schedules create (auto-id) result: %s', JSON.stringify(res));
        }
    } catch (err) {
        Logger.log('onEditHandlerSchedules error: %s', String(err));
    }
}
