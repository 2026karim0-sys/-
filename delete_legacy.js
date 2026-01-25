const fs = require('fs');
const path = require('path');

const files = [
    'services/invoicesService.ts',
    'services/documentPaymentsService.ts',
    'services/documentTemplatesService.ts',
    'types/invoices.ts'
];

files.forEach(file => {
    const fullPath = path.join(__dirname, file);
    if (fs.existsSync(fullPath)) {
        try {
            fs.unlinkSync(fullPath);
            console.log(`Deleted: ${fullPath}`);
        } catch (e) {
            console.error(`Failed to delete ${fullPath}: ${e.message}`);
        }
    } else {
        console.log(`File not found: ${fullPath}`);
    }
});
