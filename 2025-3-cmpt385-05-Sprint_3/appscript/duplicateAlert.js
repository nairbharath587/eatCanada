/**
 * Config
 */
const CONFIG = {
    sheetName: 'Clients',        // sheet to watch
    watchColumn: [8, 10],       // single number or array of numbers (A=1, B=2, ...)
    headerRows: 1,               // how many top rows to ignore (headers)
    similarityThreshold: 0.95,   // 1.0 = exact only; 0.8 = fairly similar
    notifyByEmail: false,        // true = send email, false = no email
    emailRecipient: 'none@none.com', // Session.getActiveUser().getEmail(), // recipient (change if wanted)
    notifyByToast: true,         // show a sheet toast
    colorOnMatch: '#ffcccc',     // cell background color when match found (or '' to disable)
    addCommentOnMatch: true      // add a comment to the edited cell with match info
};

/**
 * onEdit handler (installable trigger recommended if you use MailApp)
 */
function onEditNotify(e) {
    try {
        if (!e) return; // non-edit invocation
        const sh = e.range.getSheet();
        if (sh.getName() !== CONFIG.sheetName) return;

        // normalize watched columns to an array
        const watchedCols = Array.isArray(CONFIG.watchColumn) ? CONFIG.watchColumn : [CONFIG.watchColumn];

        const editedRange = e.range;
        const col = editedRange.getColumn();
        const row = editedRange.getRow();

        // only proceed if edited column is one of the watched columns
        if (!watchedCols.includes(col)) return;
        if (row <= CONFIG.headerRows) return;

        const newValue = String(e.value ?? '').trim();
        const sheet = sh;
        const lastRow = sheet.getLastRow();
        if (lastRow <= CONFIG.headerRows) {
            // still run cleanup in case highlights exist
            cleanupHighlights(sheet);
            return;
        }

        // get all values in this watch column (excluding header rows)
        const startRow = CONFIG.headerRows + 1;
        const numRows = lastRow - CONFIG.headerRows;
        const valuesRange = sheet.getRange(startRow, col, numRows, 1);
        const values = valuesRange.getValues().map(r => String(r[0] ?? '').trim());

        // compare newValue to all other cells (ignore the edited cell itself)
        const comparisons = [];
        for (let i = 0; i < values.length; i++) {
            const actualRow = startRow + i;
            if (actualRow === row) continue; // skip itself
            const other = values[i];
            if (other === '') continue;

            const sim = normalizedLevenshteinSimilarity(newValue, other);
            if (sim >= CONFIG.similarityThreshold) {
                comparisons.push({ row: actualRow, value: other, similarity: sim });
            }
        }

        const editedCell = sheet.getRange(row, col);

        if (comparisons.length === 0) {
            // No matches found -> clear any previous highlight/note for that cell
            try {
                if (CONFIG.colorOnMatch) editedCell.setBackground(null);
            } catch (err) { }
            try { editedCell.clearNote(); } catch (err) { }
            // run cleanup for all watched columns
            cleanupHighlights(sheet);
            return;
        }

        // There are matches -> handle alerting / color / note / email
        comparisons.sort((a, b) => b.similarity - a.similarity);
        const top = comparisons[0];
        const msgLines = comparisons.map(c => `Row ${c.row}: "${c.value}" (sim ${Math.round(c.similarity * 100)}%)`);
        const subject = `Sheet alert (col ${col}): "${newValue}" similar to ${comparisons.length} value(s)`;
        const body = `Edited value: "${newValue}"\n\nMatches found:\n${msgLines.join('\n')}\n\nSheet: ${CONFIG.sheetName}, Column: ${col}, Row: ${row}`;

        // Actions: toast
        if (CONFIG.notifyByToast && SpreadsheetApp.getActive()) {
            SpreadsheetApp.getActive().toast(`Similar value(s) detected (col ${col}): ${top.value} (${Math.round(top.similarity * 100)}%)`, 'Similarity alert', 5);
        }

        // Actions: color cell (edited cell)
        if (CONFIG.colorOnMatch) {
            try { editedCell.setBackground(CONFIG.colorOnMatch); } catch (err) { }
        }

        // Actions: comment / note on edited cell
        if (CONFIG.addCommentOnMatch) {
            try { editedCell.clearNote(); } catch (err) { }
            try { editedCell.setNote(`Similar values:\n${msgLines.join('\n')}`); } catch (err) { }
        }

        // Actions: email (requires installable trigger / authorization)
        if (CONFIG.notifyByEmail && CONFIG.emailRecipient) {
            try {
                MailApp.sendEmail({
                    to: CONFIG.emailRecipient,
                    subject: subject,
                    body: body
                });
            } catch (mailErr) {
                console.error('MailApp send error: ' + mailErr);
            }
        }

        // After acting on edited cell, run cleanup to ensure other cells are still consistent
        cleanupHighlights(sheet);

    } catch (err) {
        console.error('onEditNotify error: ' + err);
    }
}

/**
 * cleanupHighlights(sheet)
 * Scans each watched column for cells that are currently highlighted with CONFIG.colorOnMatch,
 * and clears the background/note if that cell no longer has any matches in its column.
 */
function cleanupHighlights(sheet) {
    try {
        if (!CONFIG.colorOnMatch) return; // nothing to do if coloring disabled
        const watchedCols = Array.isArray(CONFIG.watchColumn) ? CONFIG.watchColumn : [CONFIG.watchColumn];
        const lastRow = sheet.getLastRow();
        if (lastRow <= CONFIG.headerRows) return;

        const startRow = CONFIG.headerRows + 1;
        const numRows = lastRow - CONFIG.headerRows;

        // iterate each watched column separately
        watchedCols.forEach(function (colIndex) {
            // guard: valid column number
            if (!colIndex || colIndex < 1) return;

            const range = sheet.getRange(startRow, colIndex, numRows, 1);
            const values = range.getValues().map(r => String(r[0] ?? '').trim());
            const backgrounds = range.getBackgrounds();

            for (let i = 0; i < values.length; i++) {
                const r = startRow + i;
                const val = values[i];
                // only consider cells that currently have the configured highlight color
                const bg = (backgrounds[i] && backgrounds[i][0]) ? backgrounds[i][0] : null;
                if (!bg) continue;
                if (bg.toLowerCase() !== CONFIG.colorOnMatch.toLowerCase()) continue;

                // If cell is empty, clear formatting
                if (val === '') {
                    try { sheet.getRange(r, colIndex).setBackground(null); } catch (err) { }
                    try { sheet.getRange(r, colIndex).clearNote(); } catch (err) { }
                    continue;
                }

                // Compare this cell to all other values in the same column to see if any match remains
                let stillHasMatch = false;
                for (let j = 0; j < values.length; j++) {
                    const otherRow = startRow + j;
                    if (otherRow === r) continue;
                    const other = values[j];
                    if (other === '') continue;
                    const sim = normalizedLevenshteinSimilarity(val, other);
                    if (sim >= CONFIG.similarityThreshold) {
                        stillHasMatch = true;
                        break;
                    }
                }

                if (!stillHasMatch) {
                    // clear the highlight and note since it no longer has matches
                    try { sheet.getRange(r, colIndex).setBackground(null); } catch (err) { }
                    try { sheet.getRange(r, colIndex).clearNote(); } catch (err) { }
                }
            }
        });

    } catch (err) {
        console.error('cleanupHighlights error: ' + err);
    }
}

/**
 * Normalized Levenshtein similarity: returns 0..1 where 1.0 == identical
 */
function normalizedLevenshteinSimilarity(a, b) {
    a = String(a).toLowerCase();
    b = String(b).toLowerCase();
    if (a === b) return 1.0;
    const d = levenshtein(a, b);
    const maxLen = Math.max(a.length, b.length);
    if (maxLen === 0) return 1.0;
    return 1.0 - (d / maxLen);
}

/**
 * Levenshtein distance (classic)
 */
function levenshtein(a, b) {
    const alen = a.length;
    const blen = b.length;
    if (alen === 0) return blen;
    if (blen === 0) return alen;
    const v0 = new Array(blen + 1);
    const v1 = new Array(blen + 1);
    for (let j = 0; j <= blen; j++) v0[j] = j;
    for (let i = 0; i < alen; i++) {
        v1[0] = i + 1;
        for (let j = 0; j < blen; j++) {
            const cost = a[i] === b[j] ? 0 : 1;
            v1[j + 1] = Math.min(v1[j] + 1, v0[j + 1] + 1, v0[j] + cost);
        }
        for (let j = 0; j <= blen; j++) v0[j] = v1[j];
    }
    return v1[blen];
}
