function onSiteAdd() {
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const sitesSheet = ss.getSheetByName("Sites");

    if (!sitesSheet) {
        Logger.log("Sites sheet not found");
        return;
    }

    const lastRow = sitesSheet.getLastRow();
    if (lastRow < 2) {
        return;
    }

    // Get all data from the sheet to check multiple columns if needed
    // Assuming SITE is in Column B (index 1) and SITE_ID is in Column A (index 0)
    const range = sitesSheet.getRange(2, 1, lastRow - 1, sitesSheet.getLastColumn());
    const values = range.getValues();

    values.forEach(row => {
        const siteName = row[1]; // Column B is index 1

        // Check if Site Name is present and valid
        if (!siteName || siteName.toString().trim() === "") {
            return;
        }

        // Check if all required fields (Columns A-R, indices 0-17) are filled
        // We check the first 18 columns.
        for (let i = 0; i < 18; i++) {
            const cellValue = row[i];
            if (cellValue === undefined || cellValue === null || cellValue.toString().trim() === "") {
                // If any required field is empty, skip creating the sheet
                Logger.log(`Skipping site '${siteName}' because column ${i + 1} is empty.`);
                return;
            }
        }

        // Check if sheet already exists
        let sheet = ss.getSheetByName(siteName);

        if (!sheet) {
            try {
                Logger.log(`Creating sheet for site: ${siteName}`);
                // Insert at the end
                sheet = ss.insertSheet(siteName, ss.getNumSheets());

                // Prepare Headers
                const staticHeaders = ["CLIENT_NUMBER", "LAST", "FIRST", "FOOD_DISTRIBUTION_SITE"];
                const dateHeaders = [];
                const months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];

                // Parse Month Columns (Indices 6-17)
                for (let i = 6; i <= 17; i++) {
                    const monthName = months[i - 6];
                    const cellValue = row[i];
                    if (cellValue && cellValue.toString().trim() !== "") {
                        const days = cellValue.toString().split(",");
                        days.forEach(day => {
                            const dayTrimmed = day.trim();
                            if (dayTrimmed) {
                                dateHeaders.push(`${monthName} ${dayTrimmed}`);
                            }
                        });
                    }
                }

                const allHeaders = staticHeaders.concat(dateHeaders);
                const totalColumns = allHeaders.length;

                // Add headers
                sheet.appendRow(allHeaders);

                // Format header row
                const headerRange = sheet.getRange(1, 1, 1, totalColumns);
                headerRange.setFontWeight("bold");
                headerRange.setBackground("#4285f4");
                headerRange.setFontColor("#ffffff");

                // Freeze header row
                sheet.setFrozenRows(1);

                // Add data validation (checkboxes) for date columns
                if (dateHeaders.length > 0) {
                    const checkboxRange = sheet.getRange(2, 5, 1000, dateHeaders.length);
                    checkboxRange.insertCheckboxes();
                }

                // Auto-resize columns for better visibility
                sheet.autoResizeColumns(1, totalColumns);

            } catch (e) {
                Logger.log(`Error creating sheet for ${siteName}: ${e.toString()}`);
            }
        }
    });
}
