import { LightningElement, api } from 'lwc';

export default class InvoiceDownload extends LightningElement {
    // Salesforce fills this in with the Invoice record's Id
    @api recordId;

    handleDownload() {
        // Opens the PDF page we built, for this invoice, in a new browser tab
        window.open(`/apex/InvoicePdf?id=${this.recordId}`, '_blank');
    }
}
