import { LightningElement, api, wire, track } from 'lwc';
import getAllUsers from '@salesforce/apex/OutlookCreateEventController.getAllUsers'
import scheduleOutlookMeeting from '@salesforce/apex/OutlookCreateEventController.scheduleOutlookMeeting'
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import { CurrentPageReference } from 'lightning/navigation';


export default class OutlookCreateEvent extends LightningElement {
    @track recordId;
    @track allUsers = [];
    @track selectedUsers = [];
    @track fromDateTime;
    @track toDateTime;
    @track description;
    @track eventRec = {'Subject': '',};
    @track timeZoneOptions = [];
    @track showSpinner = false;
    @track currentUser = {};
    @track emailError = '';

    connectedCallback() {
        this.fetchAllUsersAndTimeZones();
    }
    @wire(CurrentPageReference)
    getPageRef(pageRef) {
        if (!pageRef) {
            return;
        }

        // Works for Desktop & Mobile
        const recordId =
            pageRef.state?.recordId ||
            pageRef.attributes?.recordId;

        if (recordId && recordId !== this.recordId) {
            this.recordId = recordId;
        }
    }

    handleEventChange(event){
        debugger;
        let todayDate = new Date();
        let todayStr = todayDate.toISOString().split('T')[0];
        const field = event.target.name;
        const value = event.target.value;
        if((field === 'StartDate' || field === 'EndDate') && value < todayStr){
            this.showToast('Error', 'Date should be greater than or equal to today', 'error');
            this.eventRec[field] = '';
            return;
        }
        this.eventRec[field] = value;
        if (this.eventRec.StartDate && this.eventRec.StartTime) {
            this.eventRec.StartDateTime = `${this.eventRec.StartDate}T${this.eventRec.StartTime.split('.')[0]}:00`;
        }
        if (this.eventRec.EndDate && this.eventRec.EndTime) {
            this.eventRec.EndDateTime = `${this.eventRec.EndDate}T${this.eventRec.EndTime.split('.')[0]}:00`;
        }
        console.log('event data:', JSON.stringify(this.eventRec));
        event.target.setCustomValidity('');
        event.target.reportValidity();
    }

    fetchAllUsersAndTimeZones() {
        debugger;
        getAllUsers()
            .then(result => {
                this.currentUser = result?.currentUser || {};
                this.allUsers = result?.users.length > 0 ? result.users : [];
                // this.timeZoneOptions = result?.timeZones.length > 0 ? result.timeZones.map(zone => ({ label : zone.MasterLabel + ' ' + zone.Value__c, value: zone.MasterLabel })) : [];
                // this.eventRec = { ...this.eventRec, TimeZone: 'India Standard Time' };
                this.timeZoneOptions = result?.timeZones.length > 0
                    ? result.timeZones.map(zone => ({
                        label: zone.MasterLabel + ' ' + zone.Value__c,
                        value: zone.MasterLabel
                    }))
                    : [];

                    // ✅ Force LWC to reapply the default after rendering options
                    Promise.resolve().then(() => {
                    this.eventRec = { ...this.eventRec, TimeZone: 'India Standard Time' };
                    console.log('Time zone reset to', this.eventRec.TimeZone);
                    });

            })
            .catch(error => {
                console.error('Error fetching users:', error);
            });
    }

    handleSelectedUsersChange(event){
        debugger;
        this.selectedUsers = event.detail;
        console.log('Selected Users:', JSON.stringify(this.selectedUsers));
    }

    handleUserSelection(event) {
        this.selectedUsers = event.detail.selectedRecords;
        console.log('Selected Users:', JSON.stringify(this.selectedUsers));
    }

    handleEmailsChange(event) {
        const value = event.target.value;
        if (!value) {
            this.eventRec.userList = [];
            this.emailError = 'Please enter at least one email address.';
            return;
        }

        // Split by comma
        let emails = value.split(',').map(e => e.trim()).filter(e => e);

        // Regex for validation
        let emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
        let invalids = emails.filter(e => !emailRegex.test(e));

        if (invalids.length > 0) {
            this.emailError = 'Invalid email(s): ' + invalids.join(', ');
            this.eventRec.userList = [];
        } else {
            this.emailError = null;
            this.eventRec.userList = emails;
        }
    }

    handleCreateEvent() {
        debugger;
        if(this.eventRec.userList == undefined || this.eventRec?.userList?.length <= 0){
            this.showToast('Error', 'Please select at least one attendee', 'error');
            return;
        }
        const isValid = this.validateRequiredFieldsByDataName('eventRec');
        if(!isValid){
            return;
        }

        this.showSpinner = true;
        // this.eventRec = {...this.eventRec, userList: this.selectedUsers.map(user => user.Email)};
        console.log('Creating event with users:', JSON.stringify(this.eventRec));
        scheduleOutlookMeeting({eventRec: this.eventRec, recordId: this.recordId})
        .then(result => {
            if(result){
                this.showSpinner = false;
                this.showToast(result.includes('Fail') ? 'Error' : 'Success', result, result.includes('Fail') ? 'error' : 'success');
                console.log('Meeting scheduled successfully:', result);
                this.eventRec = {};
                this.dispatchEvent(new CloseActionScreenEvent());
                // window.location.reload();
                this.closeQuickAction();
            }
        })
        .catch(error => {
            this.showSpinner = false;
            console.error('Error scheduling meeting:', error);
        });
    }

    handleCancel() {
        console.log('Event creation cancelled');
    }

    showToast(title, message, variant) {
        const event = new ShowToastEvent({ title: title, message: message, variant: variant});
        this.dispatchEvent(event);
    }

    validateRequiredFieldsByDataName(dataName) {
        const fields = this.template.querySelectorAll(`[data-name="${dataName}"]`);
        let allValid = true;
        let missingFields = [];
        fields.forEach((field) => {
            const value = field.value ? field.value.trim() : '';
            const isRequired = field.required;
            if (isRequired && !value) {
                allValid = false;
                const label = field.label || field.placeholder || field.name || 'Unnamed field';
                missingFields.push(label);
                field.setCustomValidity('This field is required.');
                field.reportValidity();
            } else {
                field.setCustomValidity('');
            }
        });
        if (!allValid) {
            this.showToast('Missing Required Fields', 'Please fill out the following:\n' + missingFields.join(', '), 'error');
        }
        return allValid;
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
}