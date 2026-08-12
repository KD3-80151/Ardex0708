import { LightningElement, wire } from 'lwc';
import getLeadsByPincodeAssignment from '@salesforce/apex/LeadOwnerAssignmentController.getLeadsByPincodeAssignment';
import { NavigationMixin } from 'lightning/navigation';

export default class LeadOwnerAssignmentComponent extends NavigationMixin(LightningElement) {
    leads;
    error;

    @wire(getLeadsByPincodeAssignment)
    wiredLeads({ error, data }) {
        if (data) {
            this.leads = data;
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.leads = undefined;
        }
    }

    navigateToRecord(event) {
        const leadId = event.target.dataset.id;
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: leadId,
                objectApiName: 'Lead',
                actionName: 'view'
            }
        });
    }
}