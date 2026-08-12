import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getLeadDetails from '@salesforce/apex/leadController.getLeadDetails';
import queryLead from '@salesforce/apex/leadController.queryLead';

import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class FlowModalLauncher extends NavigationMixin(LightningElement) {
    @api recordId;
    lead;
    isModalOpen = false;
    flowName = '';
    modalTitle = '';
    showFollowUpLwc = false;
    disable = false;
    isdeffer = false;
    showConvert = false;

    connectedCallback() {
        debugger;
        if (this.recordId) {
            getLeadDetails({ recordId: this.recordId })
                .then(result => {
                    this.lead = result;
                    console.log('lead Record:', this.lead);
                    if (this.lead.Not_Interested_Reason__c || this.lead.Rejection_Reason__c) {
                        this.disable = true;
                    } 
                    this.isdeffer = this.lead.RecordType.Name == 'SQL' ? false : true;
                    this.showConvert = this.lead.RecordType.Name == 'SQL' ? false : true;

                })
                .catch(error => {
                    console.error('Error fetching lead:', error);
                });
        } else {
            console.warn('No recordId passed to component.');
        }
    }

    handleFollowUp() {
        debugger;
        this.flowName = '';
        this.modalTitle = 'Take Follow Up';
        this.showFollowUpLwc = true;
        this.isModalOpen = true;
        this.forceMobileModalFocus();
    }

    handleDefer() {
        debugger;
        this.flowName = 'Deferred_Reason_v1';
        this.modalTitle = 'Defer Flow';
        this.showFollowUpLwc = false;
        this.isModalOpen = true;
        this.forceMobileModalFocus();
    }

    handleConvert() {
        debugger;
        queryLead({ recordId: this.recordId })
            .then(result => {
                console.log('lead record:', result);

                const companyName = (result[0].Company || '').trim();
                if (companyName.startsWith('<') || companyName.startsWith('>') || companyName.endsWith('<') || companyName.endsWith('>')) {
                    this.showToast('Error', 'Please change the company name first', 'error');
                    return;
                }

                if (result[0].Customer_type__c == 'Contractor' && result[0].Business_Unit__c == 'Infrastructure and Industrial' && result[0].Proposed_division_code__c != '02') {
                    this.showToast('Info', 'For customers with type Contractor and I&I, only two Proposal Division Codes are allowed', 'info');
                    return;
                }
                this[NavigationMixin.Navigate]({
                    type: 'standard__webPage',
                    attributes: {
                        url: `/apex/convertJourneyVFPage?id=${this.recordId}`
                    }
                }, true);
            })
            .catch(error => {
                console.error('Error:', error);
            });
    }


    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,   // success, error, warning, info
            mode: 'dismissable' // can also be 'pester' or 'sticky'
        });
        this.dispatchEvent(event);
    }

    handleStatusChange(event) {
        debugger;
        if (event.detail.status === 'FINISHED') {
            this.showToast('Success', 'Lead Reason updated successfully', 'success');
            this.isModalOpen = false;
        }
    }


    closeModal() {
        debugger;
        this.isModalOpen = false;
    }

    get flowInputVariables() {
        return [
            {
                name: 'recordId',
                type: 'String',
                value: this.recordId
            }
        ];
    }
    forceMobileModalFocus() {
    setTimeout(() => {
        try {
            // Scroll page to top
            window.scrollTo(0, 0);
            document.documentElement.scrollTop = 0;
            document.body.scrollTop = 0;

            // Force modal into view
            const modal = this.template.querySelector('.slds-modal');
            if (modal) {
                modal.scrollIntoView({
                    behavior: 'smooth',
                    block: 'center'
                });
            }
        } catch (e) {
            console.error('Mobile scroll fix failed', e);
        }
    }, 150);
}

}