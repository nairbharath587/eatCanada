// Function to add a client to their site table and sort
function addClientToSiteTable(clientNumber, lastName, firstName, siteName) {
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    // Trim whitespace from site name to avoid indexing issues
    siteName = siteName.toString().trim();
    const siteSheet = ss.getSheetByName(siteName);

    if (!siteSheet) {
        Logger.log(`Site sheet not found: ${siteName}`);
        return false;
    }

    // Check if client already exists in the site table
    const lastRow = siteSheet.getLastRow();
    if (lastRow >= 2) {
        const dataRange = siteSheet.getRange(2, 1, lastRow - 1, 1); // Just check CLIENT_NUMBER column
        const values = dataRange.getValues();

        for (let i = 0; i < values.length; i++) {
            if (values[i][0] == clientNumber) { // Use == for type coercion
                Logger.log(`Client ${clientNumber} already exists in ${siteName}, skipping`);
                return false;
            }
        }
    }

    // Add the client to the next available row
    const targetRow = lastRow + 1;

    siteSheet.getRange(targetRow, 1, 1, 4).setValues([[clientNumber, lastName, firstName, siteName]]);
    Logger.log(`Added client ${clientNumber} to ${siteName} at row ${targetRow}`);

    // Sort the sheet by CLIENT_NUMBER (column 1), excluding the header
    if (targetRow > 2) {
        const sortRange = siteSheet.getRange(2, 1, targetRow - 1, siteSheet.getLastColumn());
        sortRange.sort(1); // Sort by column 1 (CLIENT_NUMBER)
    }

    return true;
}

// Function to remove a client from a site table
function removeClientFromSiteTable(clientNumber, siteName) {
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    // Trim whitespace from site name to avoid indexing issues
    siteName = siteName.toString().trim();
    const siteSheet = ss.getSheetByName(siteName);

    if (!siteSheet) {
        Logger.log(`Site sheet not found: ${siteName}`);
        return false;
    }

    const dataRange = siteSheet.getDataRange();
    const values = dataRange.getValues();

    // Find and delete the client row
    for (let i = 1; i < values.length; i++) { // Start at 1 to skip header
        if (values[i][0] == clientNumber) { // Use == for type coercion
            siteSheet.deleteRow(i + 1); // +1 because sheet rows are 1-indexed
            Logger.log(`Removed client ${clientNumber} from ${siteName}`);
            return true;
        }
    }

    Logger.log(`Client ${clientNumber} not found in ${siteName}`);
    return false;
}

// Main function to sync clients to site tables
function syncClientsToSites() {
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const clientsSheet = ss.getSheetByName("Clients");

    if (!clientsSheet) {
        Logger.log("Clients sheet not found");
        return;
    }

    const lastRow = clientsSheet.getLastRow();
    if (lastRow < 2) {
        Logger.log("No clients found");
        return;
    }

    // Get all client data
    const dataRange = clientsSheet.getRange(2, 1, lastRow - 1, clientsSheet.getLastColumn());
    const values = dataRange.getValues();

    // Find column indices
    const headers = clientsSheet.getRange(1, 1, 1, clientsSheet.getLastColumn()).getValues()[0];
    const clientNumberCol = headers.indexOf("CLIENT_NUMBER");
    const lastNameCol = headers.indexOf("LAST");
    const firstNameCol = headers.indexOf("FIRST");
    const siteCol = headers.indexOf("FOOD_DISTRIBUTION_SITE");

    if (clientNumberCol === -1 || lastNameCol === -1 || firstNameCol === -1 || siteCol === -1) {
        Logger.log("Required columns not found in Clients sheet");
        Logger.log(`CLIENT_NUMBER col: ${clientNumberCol}, LAST col: ${lastNameCol}, FIRST col: ${firstNameCol}, FOOD_DISTRIBUTION_SITE col: ${siteCol}`);
        return;
    }

    Logger.log(`Found ${values.length} client rows to process`);

    // Build a map of clients and their current sites from the Clients sheet
    const clientSiteMap = {};
    values.forEach((row, index) => {
        const clientNumber = row[clientNumberCol];
        const lastName = row[lastNameCol];
        const firstName = row[firstNameCol];
        const siteName = row[siteCol] ? row[siteCol].toString().trim() : "";

        if (clientNumber && lastName && firstName && siteName) {
            clientSiteMap[clientNumber] = {
                lastName: lastName,
                firstName: firstName,
                siteName: siteName
            };
        }
    });

    // Track which clients we've already processed to avoid duplicates
    const processedClients = new Set();

    // Get all site sheets and check for clients that need to be moved or removed
    const allSheets = ss.getSheets();
    allSheets.forEach(sheet => {
        const sheetName = sheet.getName().trim();

        // Skip non-site sheets
        if (sheetName === "Sites" || sheetName === "Clients") {
            return;
        }

        const sheetData = sheet.getDataRange().getValues();
        if (sheetData.length < 2) return; // Skip if only header or empty

        // Check each client in this site sheet
        for (let i = 1; i < sheetData.length; i++) {
            const clientNumber = sheetData[i][0];

            if (!clientNumber) continue;

            // Check if this client should still be in this site
            if (clientSiteMap[clientNumber]) {
                const correctSite = clientSiteMap[clientNumber].siteName;

                if (correctSite !== sheetName) {
                    // Client has moved to a different site
                    Logger.log(`Client ${clientNumber} moved from ${sheetName} to ${correctSite}`);
                    removeClientFromSiteTable(clientNumber, sheetName);

                    // Only add to new site if not already processed
                    if (!processedClients.has(clientNumber)) {
                        addClientToSiteTable(
                            clientNumber,
                            clientSiteMap[clientNumber].lastName,
                            clientSiteMap[clientNumber].firstName,
                            correctSite
                        );
                        processedClients.add(clientNumber);
                    }
                } else {
                    // Client is in the correct site, mark as processed
                    processedClients.add(clientNumber);
                }
            } else {
                // Client no longer exists in Clients sheet, remove from site
                Logger.log(`Client ${clientNumber} no longer in Clients sheet, removing from ${sheetName}`);
                removeClientFromSiteTable(clientNumber, sheetName);
            }
        }
    });

    // Add any remaining clients that weren't found in any site sheet
    Object.keys(clientSiteMap).forEach(clientNumber => {
        if (!processedClients.has(clientNumber)) {
            const client = clientSiteMap[clientNumber];
            Logger.log(`Adding new client ${clientNumber} to ${client.siteName}`);
            addClientToSiteTable(clientNumber, client.lastName, client.firstName, client.siteName);
        }
    });
}

// Trigger function for onChange events
function onClientChange(e) {
    // This function will be called when the Clients sheet changes
    // Full sync to handle all changes including site moves
    syncClientsToSites();
}
