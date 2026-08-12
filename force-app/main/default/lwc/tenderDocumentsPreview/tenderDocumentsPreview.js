import { LightningElement, api, track, wire } from 'lwc';
import getSubDocsForOpportunity from '@salesforce/apex/folderFileManagerController.getSubDocsForOpportunity';

export default class TenderDocumentsPreview extends LightningElement {

    @api recordId;

    @track subDocs = [];
    @track noFiles = false;

    @wire(getSubDocsForOpportunity, { oppId: '$recordId' })
    wiredDocs({ data, error }) {
        debugger;
        if (data) {
            this.subDocs = data;
            this.noFiles = (data.length === 0);
        }
        else if (error) {
            console.error('Error fetching sub docs:', error);
            this.noFiles = true;
        }
    }

    openInNewTab(event) {
        const url = event.target.dataset.url;
        if (url) {
            window.open(url, "_blank");
        }
    }
}
