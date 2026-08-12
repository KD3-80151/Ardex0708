import { LightningElement, api, wire,track } from 'lwc';
import getPicklistValues from '@salesforce/apex/TechnicalApprovalController.getPicklistValues';
import getOpportunityDetails from '@salesforce/apex/TechnicalApprovalController.getOpportunityDetails';
import createLeadAndUpdateOpportunity from '@salesforce/apex/TechnicalApprovalController.createLeadAndUpdateOpportunity';
import updateSubStageOnly from '@salesforce/apex/TechnicalApprovalController.updateSubStageOnly';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import LightningModal from 'lightning/modal';
import { CurrentPageReference } from 'lightning/navigation';


export default class TechnicalApprovalAction extends LightningModal {
    @api recordId;
    // businessUnitValue = '';
    // proposedDivisionCodeValue = '';
    // businessUnitOptions = [];
    // proposedDivisionCodeOptions = [];
    samplingSubStageOptions = [];
    // @track phoneNo = '';
    // @track company = '';
    @track selectedSubStage = '';
    @track showSubStage = false;
    contactOptions = [];
    @track selectedContactId = '';
    showContactCombo = false;
    @track opp = {};
    @track contacts = [];
    productNames = [];
    @track subStageValue = '';
    @track hasContractorDetails = false;
    
    isLoading = true;
    isProcessing = false;
    showContactSelection = false;
    @wire(CurrentPageReference)
    pageRef;
    connectedCallback() {
        debugger;
        if (!this.recordId) {
            const urlParams = new URL(window.location.href).searchParams;
            this.recordId = urlParams.get('recordId');
        }
        console.log('recordId ===> ' + this.recordId);
        if(!this.recordId){
            this.recordId = this.pageRef.state?.recordId || this.pageRef.attributes?.recordId;
        }
        this.fetchOpportunityData();
    }

    fetchOpportunityData() {
        getOpportunityDetails({ opportunityId: this.recordId })
            .then(result => {
                debugger;
                this.opp = result.opportunity;
                this.contacts = result.contacts || [];
                this.showSubStage = !this.opp.Sub_Stage__c && this.opp?.Samples__r?.length > 0;
                this.hasContractorDetails = this.opp?.Contractor_Details__c;
                if (this.contacts.length === 1) {
                    this.selectedContactId = this.contacts[0].Id;
                    this.showContactSelection = false;
                } else if (this.contacts.length > 1) {
                    this.contactOptions = this.contacts.map(c => {
                        const first = c.FirstName ? c.FirstName : '';
                        const last = c.LastName ? c.LastName : '';
                        const name = `${first} ${last}`.trim();
                        const phone = c.Phone ? ` - ${c.Phone}` : '';
                        return {
                            label: `${name}${phone}`,
                            value: c.Id
                        };
                    });
                    this.showContactSelection = true;
                } else {
                    this.showContactSelection = false;
                }
            })
            .catch(error => {
                this.showToast('Error', error.body.message, 'error');
            })
            .finally(() => {
                this.isLoading = false;
            });
    }

    handleSubStageChange(event) {
        this.subStageValue = event.detail.value;
        if (this.subStageValue === 'Accepted') {
            this.showContactSelection = (this.contacts.length > 1);
        } else {
            this.showContactSelection = false;
        }
    }

    handleContactChange(event) {
        this.selectedContactId = event.detail.value;
    }

    @wire(getPicklistValues)
    wiredPicklistValues({ error, data }) {
        debugger;
        if (data) {
            // this.businessUnitOptions = data.Business_Unit__c;
            // this.proposedDivisionCodeOptions = data.Proposed_division_code__c;
            this.samplingSubStageOptions = data.Sub_Stage__c;
            this.isLoading = false;
        } else if (error) {
            console.error('Error fetching picklist values: ', error);
            this.showToast('Error', 'Failed to load picklist values.', 'error');
            this.isLoading = false;
        }
    }

    // handleUnitChange(event) {
    //     this.businessUnitValue = event.detail.value;
    // }

    // handleCodeChange(event) {
    //     this.proposedDivisionCodeValue = event.detail.value;
    // }
    // handlePhoneChange(event) {
    //     this.phoneNo = event.detail.value;
    // }

    // handleCompanyChange(event) {
    //     this.company = event.detail.value;
    // }

    handleCancel() {
        this.dispatchEvent(new CloseActionScreenEvent());
        this.closeQuickAction();
    }

    async handleCreateLead() {
        debugger;
        // if (!this.businessUnitValue || !this.proposedDivisionCodeValue || !this.phoneNo) {
        if (!this.selectedContactId) {
            this.showToast('Validation Error', 'Please select any contact!!', 'error');
            return;
        }
        if(this.showSubStage && !this.subStageValue){
            this.showToast('Validation Error', 'Please select Sub Stage!!', 'error');
            return;
        }

        this.isProcessing = true;
        try {
            if (this.subStageValue === 'Rejected' || this.opp.Sub_Stage__c == 'Rejected') {
                await updateSubStageOnly({
                    opportunityId: this.recordId,
                    subStageValue: 'Rejected'
                });
                this.showToast('Success', 'Sub Stage updated to Rejected.', 'success');
            }else{
            // if (this.subStageValue === 'Accepted' || this.opp.Sub_Stage__c == 'Accepted') {
                if (!this.selectedContactId) {
                    this.showToast('Error', 'Please select a contact.', 'error');
                    return;
                }
                let leadId = await createLeadAndUpdateOpportunity({
                    opportunityId: this.recordId,
                    selectedContactId: this.selectedContactId
                });
                console.log('Lead ID => ', leadId);
                this.showToast('Success', 'Technical Approval completed.', 'success');
            }
            this.dispatchEvent(new CloseActionScreenEvent());  
            this.closeQuickAction();
        } catch (error) {
            console.log('FULL ERROR >> ', JSON.stringify(error));
            let errorMessage = 'An unknown error occurred.';
            if (error.body && error.body.message) {
                errorMessage = error.body.message;
                console.log('Error object:', JSON.stringify(error));
            } else if (error.message) {
                errorMessage = error.message;
                console.log('Error:', JSON.stringify(error));
            }
            this.showToast('Error', errorMessage, 'error');
        } finally {
            this.isProcessing = false;
        }
    }
    closeQuickAction() {
        debugger;
        this.dispatchEvent(
            new CustomEvent('closeaction', {
                bubbles: true,
                composed: true
            })
        );
    }
    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
        });
        this.dispatchEvent(event);
    }
}