import { LightningElement, api, track, } from 'lwc';
import getDocumentsOnLead from '@salesforce/apex/folderFileManagerController.getDocumentsOnLead';
export default class LeadFolderFileManager extends LightningElement {
 @api recordId;
 @track documentList = [];
 @track showDocumentDic = true;
 @track selectedFileUrl = null;
 @track showDocumentDiv = false;
    connectedCallback() {
        this.loadDocuments();
    }

    loadDocuments() {
    getDocumentsOnLead({ leadId: this.recordId })
    .then(result => {
        this.documentList = result;
        this.showDocumentDiv = result && result.length > 0;
    })
    .catch(error => {
        console.error('Error loading documents:', error);
    });
}


   toggleSection(event) {
    const section = event.currentTarget.nextElementSibling;
    const icon = event.currentTarget.querySelector('.toggle-icon');

    if (section) {
        const isOpen = section.style.display === "block";
        section.style.display = isOpen ? "none" : "block";

        if (icon) {
            icon.classList.toggle("rotated", !isOpen);
        }
    }
}


    handleFileSelect(event) {
        const fileUrl = event.target.dataset.url;
        if (fileUrl) {
            this.selectedFileUrl = fileUrl;
        }
    }
}