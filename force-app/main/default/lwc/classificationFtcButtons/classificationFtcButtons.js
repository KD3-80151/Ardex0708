import { LightningElement, api, wire } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import Id from '@salesforce/user/Id';
import createManagerTask from '@salesforce/apex/leadController.createManagerTask';
import handleManagerNotInterested from '@salesforce/apex/leadController.handleManagerNotInterested';
import { getObjectInfo, getPicklistValues } from 'lightning/uiObjectInfoApi';
import LEAD_OBJECT from '@salesforce/schema/Lead';
import REASON_FIELD from '@salesforce/schema/Lead.Not_Interested_Reason__c';

const FIELDS = [
    'Lead.RecordTypeId',
    'Lead.LastName',
    'Lead.Phone',
    'Lead.Company',
    'Lead.Customer_type__c',
    'Lead.Project__c',
    'Lead.PostalCode',
    'Lead.Business_Unit__c',
    'Lead.Sales_Response__c',
    'Lead.OwnerId'
];

export default class ClassificationButtons extends NavigationMixin(LightningElement) {
    @api recordId;
niReasonOptions = [];
    isModalOpen     = false;
    flowName        = '';
    modalTitle      = '';
    showFollowUpLwc = false;
    status;
    disableInt      = false;
    intClass        = 'custom-btn success';

    recordTypeId;
    recordTypeName;

    loggedInUserId = Id;

    // Lead field values
    lastName;
    mobile;
    company;
    customerType;
    project;
    postalCode;
    businessCode;
    ownerId;

    // ── Manager Not Interested modal state ────────────────────────────────────
    isManagerNIModalOpen   = false;
    selectedNIReason       = '';
    showFollowUpSection    = false;
    niComments             = '';
    followUpSelectedValue  = '';
    followUpCalculatedDate = '';


    followUpDurationOptions = [
        { label: '1 Day',    value: '1_day'   },
        { label: '2 Days',   value: '2_day'   },
        { label: '3 Days',   value: '3_day'   },
        { label: '7 Days',   value: '7_day'   },
        { label: '2 Weeks',  value: '2_week'  },
        { label: '3 Months', value: '3_month' },
        { label: '6 Months', value: '6_month' }
    ];

    // ─────────────────────────────────────────────────────────────────────────
    // Wire handlers
    // ─────────────────────────────────────────────────────────────────────────
@wire(getObjectInfo, { objectApiName: LEAD_OBJECT })
    leadInfo;

    @wire(getPicklistValues, { 
        recordTypeId: '$leadInfo.data.defaultRecordTypeId', 
        fieldApiName: REASON_FIELD 
    })
    wiredReasonPicklist({ error, data }) {
        if (data) {
            this.niReasonOptions = data.values;
        } else if (error) {
            console.error('Error fetching picklist:', error);
        }
    }
    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    wiredRecord({ error, data }) {
        if (data) {
            this.recordTypeId = getFieldValue(data, 'Lead.RecordTypeId');
            this.lastName     = getFieldValue(data, 'Lead.LastName');
            this.mobile       = getFieldValue(data, 'Lead.Phone');
            this.company      = getFieldValue(data, 'Lead.Company');
            this.customerType = getFieldValue(data, 'Lead.Customer_type__c');
            this.project      = getFieldValue(data, 'Lead.Project__c');
            this.postalCode   = getFieldValue(data, 'Lead.PostalCode');
            this.businessCode = getFieldValue(data, 'Lead.Business_Unit__c');
            this.ownerId      = getFieldValue(data, 'Lead.OwnerId');

            this.disableInt = getFieldValue(data, 'Lead.Sales_Response__c') === 'Rejected';
            if (this.disableInt) {
                this.intClass = 'custom-btn disabled';
            }

            console.log('customerType  :', this.customerType);
            console.log('ownerId       :', this.ownerId);
            console.log('loggedInUserId:', this.loggedInUserId);
        } else if (error) {
            console.error('Error fetching Lead:', error);
            this.showToast('Error', 'Error fetching record', 'error');
        }
    }

    @wire(getRecord, { recordId: '$recordTypeId', fields: ['RecordType.Name'] })
    wiredRecordType({ error, data }) {
        if (data) {
            this.recordTypeName = getFieldValue(data, 'RecordType.Name');
            this.status = this.recordTypeName;
        } else if (error) {
            console.error('Error fetching RecordType:', error);
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Safe ID comparison — handles 15-char vs 18-char Salesforce ID mismatch
    // ─────────────────────────────────────────────────────────────────────────
    isSameUser(idA, idB) {
        if (!idA || !idB) return false;
        return idA.substring(0, 15) === idB.substring(0, 15);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Button handlers
    // ─────────────────────────────────────────────────────────────────────────

    handleInterested() {
        if (!this.postalCode   || this.postalCode.trim()   === '') { this.showToast('Missing Postal Code',   'Please enter Postal Code.',    'error'); return; }
        if (!this.businessCode || this.businessCode.trim() === '') { this.showToast('Missing Business Unit', 'Please enter Business Unit.',  'error'); return; }
        if (!this.lastName     || this.lastName.trim()     === '') { this.showToast('Missing Last Name',     'Please enter Last Name.',      'error'); return; }
        if (!this.mobile       || this.mobile.trim()       === '') { this.showToast('Missing Mobile Number', 'Please enter Mobile Number.',  'error'); return; }
        if (!this.company      || this.company.trim()      === '') { this.showToast('Missing Company',       'Please enter Company.',        'error'); return; }
        if (!this.customerType || this.customerType.trim() === '') { this.showToast('Missing Customer Type', 'Please select Customer Type.', 'error'); return; }
        if (!this.project      || this.project.trim()      === '') { this.showToast('Missing Project',       'Please enter Project.',        'error'); return; }

        // markAsInterested Apex method is currently commented out — wire this up when ready
        // markAsInterested({ leadId: this.recordId }) ...
    }

    handleNotInterested() {
        // Guard: wait for wire to finish loading
        if (!this.ownerId || !this.loggedInUserId) {
            this.showToast('Please Wait', 'Record data is still loading. Please try again.', 'warning');
            return;
        }

        // FIX: use lowercase comparison to match exact picklist value 'Channel partner'
        const isChannelPartner    = this.customerType?.toLowerCase() === 'channel partner';
        const isOwnerLoggedInUser = this.isSameUser(this.ownerId, this.loggedInUserId);

        console.log('isChannelPartner    :', isChannelPartner);
        console.log('isOwnerLoggedInUser :', isOwnerLoggedInUser);

        // ── Case 1: Channel Partner + Owner = logged-in user
        //    → Sales person: notify manager, no modal
        if (isChannelPartner && isOwnerLoggedInUser) {
            this.showToast(
                'Notification Sent',
                'The Notification has been sent to your manager.',
                'success'
            );

            createManagerTask({ leadId: this.recordId, ownerName: this.lastName })
                .then(() => {
                    console.log('Manager task and notification created successfully.');
                })
                .catch(error => {
                    console.error('Error creating manager task:', error);
                    this.showToast('Error', 'Failed to notify manager. Please contact admin.', 'error');
                });
            return;
        }

        // ── Case 2: Channel Partner + Owner ≠ logged-in user
        //    → Manager clicking: show reason modal
        if (isChannelPartner && !isOwnerLoggedInUser) {
            this.resetManagerNIModal();
            this.isManagerNIModalOpen = true;
            this.forceMobileModalFocus();
            return;
        }

        // ── Case 3: Non Channel Partner → default flow modal
        this.flowName        = 'Update_Journey_Reason_Flow';
        this.modalTitle      = 'Not Interested Reason';
        this.showFollowUpLwc = false;
        this.isModalOpen     = true;
        this.forceMobileModalFocus();
    }

    handleDefer() {
        this.flowName        = 'Update_Journey_Rejected_Reason';
        this.modalTitle      = 'Lead Rejected Reason';
        this.showFollowUpLwc = false;
        this.isModalOpen     = true;
        this.forceMobileModalFocus();
    }

    handleJunk() {
        this.flowName        = 'Update_Journey_Junk_Reason_Flow';
        this.modalTitle      = 'Lead Junk Reason';
        this.showFollowUpLwc = false;
        this.isModalOpen     = true;
        this.forceMobileModalFocus();
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Manager Not Interested modal handlers
    // ─────────────────────────────────────────────────────────────────────────

    handleNIReasonChange(event) {
        this.selectedNIReason = event.detail.value;
        // This logic remains the same, which triggers the visibility
        this.showFollowUpSection = (this.selectedNIReason === 'Follow Up'); 

        if (!this.showFollowUpSection) {
            this.followUpSelectedValue  = '';
            this.followUpCalculatedDate = '';
        }
    }

    handleFollowUpDurationChange(event) {
        this.followUpSelectedValue = event.detail.value;
        this.calculateFollowUpDate();
    }

    calculateFollowUpDate() {
        const today  = new Date();
        let nextDate = new Date(today);

        switch (this.followUpSelectedValue) {
            case '1_day':   nextDate.setDate(today.getDate() + 1);   break;
            case '2_day':   nextDate.setDate(today.getDate() + 2);   break;
            case '3_day':   nextDate.setDate(today.getDate() + 3);   break;
            case '7_day':   nextDate.setDate(today.getDate() + 7);   break;
            case '2_week':  nextDate.setDate(today.getDate() + 14);  break;
            case '3_month': nextDate.setMonth(today.getMonth() + 3); break;
            case '6_month': nextDate.setMonth(today.getMonth() + 6); break;
        }

        this.followUpCalculatedDate = nextDate.toISOString().split('T')[0];
    }

    handleNICommentsChange(event) {
        this.niComments = event.detail.value;
    }

    handleManagerNISave() {
        if (!this.selectedNIReason) {
            this.showToast('Missing Reason', 'Please select a Not Interested reason.', 'error');
            return;
        }
        if (this.showFollowUpSection && !this.followUpCalculatedDate) {
            this.showToast('Missing Follow Up Date', 'Please select a Follow Up duration.', 'error');
            return;
        }

        handleManagerNotInterested({
            leadId      : this.recordId,
            reason      : this.selectedNIReason,
            followUpDate: this.followUpCalculatedDate || null,
            comments    : this.niComments || ''
        })
        .then(() => {
            const msg = this.showFollowUpSection
                ? 'Follow Up date saved successfully.'
                : 'Lead marked as Lost successfully.';
            this.showToast('Success', msg, 'success');
            this.isManagerNIModalOpen = false;

            setTimeout(() => {
                this[NavigationMixin.Navigate]({
                    type: 'standard__recordPage',
                    attributes: { recordId: this.recordId, objectApiName: 'Lead', actionName: 'view' }
                }, true);
            }, 1000);
        })
        .catch(error => {
            console.error('Error saving manager NI:', error);
            this.showToast('Error', error?.body?.message || 'Something went wrong.', 'error');
        });
    }

    closeManagerNIModal() {
        this.isManagerNIModalOpen = false;
    }

    resetManagerNIModal() {
        this.selectedNIReason      = '';
        this.showFollowUpSection   = false;
        this.followUpSelectedValue  = '';
        this.followUpCalculatedDate = '';
        this.niComments            = '';
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Existing flow modal handlers
    // ─────────────────────────────────────────────────────────────────────────

    handleStatusChange(event) {
        if (event.detail.status === 'FINISHED') {
            this.showToast('Success', 'Lead Reason updated successfully', 'success');
            this.isModalOpen = false;
        }
    }

    closeModal() {
        this.isModalOpen = false;
    }

    get flowInputVariables() {
        return [{ name: 'recordId', type: 'String', value: this.recordId }];
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Getters
    // ─────────────────────────────────────────────────────────────────────────

    get isFTC() { return this.status === 'FTC'; }
    get isMQL() { return this.status === 'MQL'; }
    get isSQL() { return this.status === 'SQL'; }

    // ─────────────────────────────────────────────────────────────────────────
    // Utilities
    // ─────────────────────────────────────────────────────────────────────────

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant, mode: 'dismissable' }));
    }

    forceMobileModalFocus() {
        setTimeout(() => {
            try {
                window.scrollTo(0, 0);
                document.documentElement.scrollTop = 0;
                document.body.scrollTop = 0;
                const modal = this.template.querySelector('.custom-modal');
                if (modal) { modal.scrollIntoView({ behavior: 'smooth', block: 'center' }); }
            } catch (e) {
                console.error('Mobile modal focus failed', e);
            }
        }, 150);
    }
}