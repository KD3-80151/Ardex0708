import { LightningElement, api, track } from 'lwc';
// import getSingleJourney from '@salesforce/apex/JourneyController.getSingleJourney';
// import getJourneyAndLeadDetails from '@salesforce/apex/JourneyController.getJourneyAndLeadDetails';
// import createJourney from '@salesforce/apex/JourneyController.createJourney';
// import getPicklistValuesForJourney from '@salesforce/apex/JourneyController.getPicklistValuesForJourney';
// import { ShowToastEvent } from 'lightning/platformShowToastEvent';

// import { NavigationMixin } from 'lightning/navigation';

export default class JourneySingleTab extends NavigationMixin(LightningElement) {
    // @api recordId;
    // @track journey;
    // @track journeyName;
    // @track journeySource;
    // @track journeySubSource;
    // @track journeyFirstName;
    // @track journeyLastNmae;
    // @track journeyMobile;

    // @track isOpenTab = true;
    // @track isClosedTab = false;
    // @track showJourneyList = true;
    // @track showAddJourneyForm = false;

    // @track firstName;
    // @track lastName;
    // @track company;
    // @track phone;
    // @track source;
    // @track subsource;
    // @track leadId;
    // @track sourceOptions = [];
    // @track subsourceOptions = [];

    // sourceOptions = [
    //     { label: 'Website', value: 'Website' },
    //     { label: 'QR Code', value: 'QR Code' },
    //     { label: 'Exhibition', value: 'Exhibition' },
    //     { label: 'Project database', value: 'Project database' },
    //     { label: 'Specification', value: 'Specification' },
    //     { label: 'Referrals', value: 'Referrals' },
    //     { label: 'Direct', value: 'Direct' }
    // ];


    // subsourceOptions = [
    //     { label: 'Project database [Construction, Rera]', value: 'Project database [Construction, Rera]' },
    //     { label: 'Specification [Consultant alerts, Manual]', value: 'Specification [Consultant alerts, Manual]' },
    //     { label: 'Referrals [Dealers, Contractors]', value: '	Referrals [Dealers, Contractors]' },
    //     { label: 'Direct [Gen by sales, Outbound calls]	', value: 'Direct [Gen by sales, Outbound calls]	' }
    // ];



    // connectedCallback() {
    //     debugger;
    //     setTimeout(() => {
    //         if (!this.recordId) {
    //             const url = window.location.href;
    //             const match = url.match(/\/Journey__c\/([^/]+)/);
    //             if (match) {
    //                 this.recordId = match[1];
    //             }
    //         }
    //         this.loadJourney();
    //         this.loadJourneyDetails();
    //          this.loadPicklistValues(); 
    //     }, 500);
    // }

    // loadPicklistValues() {
    //     getPicklistValuesForJourney()
    //         .then(result => {
    //             debugger;
    //             if (result) {
    //                 this.sourceOptions = this.mapToLabelValuePair(result['Source__c']);
    //                 this.subsourceOptions = this.mapToLabelValuePair(result['Sub_Source__c']);
    //             }
    //         })
    //         .catch(error => {
    //             console.error('Error loading picklist values:', error);
    //         });
    // }

    // mapToLabelValuePair(list) {
    //     debugger;
    //     return list.map(item => ({
    //         label: item,
    //         value: item
    //     }));
    // }

    // loadJourney() {
    //     getSingleJourney({ journeyId: this.recordId })
    //         .then((data) => {
    //             debugger;
    //             this.journey = data.journey;
    //             if (this.journey) {
    //                 this.journeyFirstName = this.journey.First_Name__c;
    //                 this.journeyLastNmae = this.journey.Last_Name__c;
    //                 this.journeyMobile = this.journey.Mobile__c;
    //                 this.journeySource = this.journey.Source__c;
    //                 this.journeySubSource = this.journey.Sub_Source__c;
    //             }
    //         })
    //         .catch((error) => {
    //             console.error('Error:', error);
    //         });
    // }

    // get openJourneys() {
    //     debugger;
    //     return this.journey && this.journey.Status__c !== 'Convert' ? [this.journey] : [];
    // }

    // get closedJourneys() {
    //     debugger;
    //     return this.journey && this.journey.Status__c === 'Convert' ? [this.journey] : [];
    // }

    // get journeySummary() {
    //     const parts = [];

    //     if (this.journeyFirstName) {
    //         parts.push(this.journeyFirstName);
    //     }
    //     if (this.journeyLastNmae) {
    //         parts.push(this.journeyLastNmae);
    //     }
    //     if (this.journeySource) {
    //         parts.push(this.journeySource);
    //     }
    //     if (this.journeySubSource) {
    //         parts.push(this.journeySubSource);
    //     }

    //     return parts.join(' - ');
    // }

    // // Tab switching logic
    // showOpenTab() {
    //     debugger;
    //     this.isOpenTab = true;
    //     this.isClosedTab = false;
    // }

    // showClosedTab() {
    //     this.isOpenTab = false;
    //     this.isClosedTab = true;
    // }

    // get openTabClass() {
    //     debugger;
    //     return this.isOpenTab ? 'slds-button slds-button_neutral slds-button_brand' : 'slds-button slds-button_neutral';
    // }

    // get closedTabClass() {
    //     debugger;
    //     return this.isClosedTab ? 'slds-button slds-button_neutral slds-button_brand' : 'slds-button slds-button_neutral';
    // }

    // handleClose() {
    //     debugger;
    //     const closeEvent = new CustomEvent('close');
    //     this.dispatchEvent(closeEvent);
    // }
    // handleAddJourney() {
    //     debugger;
    //     this.showJourneyList = false;
    //     this.showAddJourneyForm = true;
    // }
    // handleCancel() {
    //     debugger;
    //     this.showAddJourneyForm = false;
    //     this.showJourneyList = false;
    // }

    // loadJourneyDetails() {
    //     getJourneyAndLeadDetails({ journeyId: this.recordId })
    //         .then(data => {
    //             debugger;
    //             this.leadId = data.leadId;
    //             this.firstName = data.firstName;
    //             this.lastName = data.lastName;
    //             this.company = data.company;
    //             this.phone = data.phone;
    //             this.source = data.source;
    //             this.subsource = data.subsource;
    //             this.error = undefined;
    //         })
    //         .catch(error => {
    //             console.error('Error loading journey data:', error);
    //             this.error = error;
    //         });
    // }


    // handleSourceChange(event) {
    //     debugger;
    //     this.source = event.detail.value;
    // }

    // handleSubsourceChange(event) {
    //     debugger;
    //     this.subsource = event.detail.value;
    // }

    // handleSave() {
    //     debugger;
    //     createJourney({ leadId: this.leadId, source: this.source, subsource: this.subsource })
    //         .then((newJourneyId) => {
    //             this.dispatchEvent(
    //                 new ShowToastEvent({
    //                     title: 'Success',
    //                     message: 'Journey created successfully',
    //                     variant: 'success'
    //                 })
    //             );
    //             this[NavigationMixin.Navigate]({
    //                 type: 'standard__recordPage',
    //                 attributes: {
    //                     recordId: newJourneyId,
    //                     objectApiName: 'Journey__c',
    //                     actionName: 'view'
    //                 }
    //             });
    //         })
    //         .catch(error => {
    //             this.dispatchEvent(
    //                 new ShowToastEvent({
    //                     title: 'Error',
    //                     message: error.body?.message || error.message,
    //                     variant: 'error'
    //                 })
    //             );
    //         });
    // }

    // handleCancel() {
    //     debugger;
    //     this.dispatchEvent(new CustomEvent('close'));
    // }


}