import { LightningElement,track,api } from 'lwc';
// import searchLeadsAndContacts from '@salesforce/apex/leadController.searchLeadsAndContacts';
// import { NavigationMixin } from 'lightning/navigation';
// import { ShowToastEvent } from 'lightning/platformShowToastEvent';
export default class CreateLead extends NavigationMixin(LightningElement) {

    // @track searchKey = '';
    // @track leads = [];
    // @track contacts = [];
    // @track noRecordsFound = false;
    // @track selectedLead_Contact;
    // @track selectedType;
    // @track showHeader = false;
    // @track selectedRecord;
    // @track newLead = false;
    // @track editLead = false;
    // @track addJourney = false;
    // @track showJourney = false;
    // @track isSearch = false;
    // @track existingLead ='';
    // @track existingEmail ='';
    
    // @track isButtonDisabled = true;
   
    
    // handleInputChange(event) {
    //     debugger;
    //     this.searchKey = event.target.value;
    //     this.isButtonDisabled = this.searchKey.length < 3;
    //     if(!this.isButtonDisabled ){
    //         this.existingEmail = this.searchKey;
    //     }if(this.searchKey == ""){
    //         this.existingEmail = this.searchKey;
    //     }

    // }

    //  handleSearch() {
    //     debugger;
    //     this.searchKey = this.searchKey.trim();
    //     console.log('this.searchKey:::++',this.searchKey);
    //     if (this.searchKey && this.searchKey.trim().length >= 3) {

    //          let value = this.searchKey.trim();

        
    //         if (/^[0-9]+$/.test(value)) {
    //             if (!/^[0-9]{10,15}$/.test(value)) {
    //                 this.showToast('Error', 'Enter a valid Phone Number (10–15 digits)', 'error');
    //                 return;
    //             }
    //         } 
       
    //         else {
    //             if (!/^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$/.test(value)) {
    //                 this.showToast('Error', 'Enter a valid Email Address (example: user@example.com)', 'error');
    //                 return;
    //             }
    //         }

    //         this.isSearch = true;
    //         this.searchLead = this.searchKey;
    //         this.searchLeads();
            
    //     }
    // }

    // handleFirstEvent(event){
    //     debugger;
    //      console.log('First Event Received:', event.detail.message);
    //      this.searchKey = event.detail.message;
    //      this.searchLeads();


    // }

    // handlePopupClose() {
    //     debugger;
    //     this.newLead  = false;
    //     this.editLead = false;
    //     this.addJourney = false;
    //     this.showJourney = false;
    //     this.selectedRecord = null;
    //     this.searchLeads();
        

    // }

    // // Handle click on Journey row and open record in new tab
    // handleLeadClick(event) {
    //     const journeyId = event.currentTarget.dataset.id;
        
    //     // Construct full URL and open in new tab
    //     const baseUrl = window.location.origin;
    //     const url = `${baseUrl}/${journeyId}`;
    //     window.open(url, '_blank');
    // }


    // searchLeads(){
    //     debugger;
    //     searchLeadsAndContacts({ searchKey: this.searchKey })
    //             .then(result => {
                    
    //                 this.contacts = result.contacts;
    //                 this.leads = result.leads;
    //                 this.noRecordsFound = (this.leads.length === 0 && this.contacts.length === 0);
    //                 this.leads = result.leads.map(lead => {
    //                     const journeyList = lead.Journeys__r || [];
    //                     const journeyCount = journeyList.length;
    //                     const incudeStages = ['New', 'ATC', 'Qualified', 'Connected', 'Not connected', 'Visited', 'Engaged', 'Need Sample', 'Deferred'];
    //                     const hasOpenJourney = journeyList.some(journey => incudeStages.includes(journey.Status__c));
    //                     return {
    //                         ...lead,
    //                         JourneyCount: journeyCount,
    //                         hasOpenJourney: hasOpenJourney
    //                     };
    //                 });

    //                 this.contacts = result.contacts.map(contact => {
    //                     const journeyList = contact.Journeys__r || [];
    //                     const journeyCount = journeyList.length;
    //                     const incudeStages = ['New', 'ATC', 'Qualified', 'Connected', 'Not connected', 'Visited', 'Engaged', 'Need Sample', 'Deferred'];
    //                     const hasOpenJourney = journeyList.some(journey => incudeStages.includes(journey.Status__c));
    //                     return {
    //                         ...contact,
    //                         JourneyCount: journeyCount,
    //                         hasOpenJourney: hasOpenJourney
    //                     };
    //                 });

    //                 if(this.leads != null && this.leads.length > 0){
    //                     this.showHeader = true;
    //                 }
    //                 if(this.contacts != null && this.contacts.length > 0){
    //                     this.showHeader = true;
    //                 }
    //             })
    //             .catch(error => {
    //                 console.error(error);
    //                 this.leads = [];
    //                 this.contacts = [];
    //                 this.noRecordsFound = true;
    //             });

    // }

    // handleMenuSelect(event) {
    //     debugger;
    //     const selectedAction = event.detail.value;
    //     console.log('Selected menu item:', selectedAction);
    
    //     switch (selectedAction) {
    //         case 'edit':
    //             // Call your edit logic
                
    //             this.editDetails(event);
    //             break;
    //         case 'addJourney':
    //             this.handleJourneys(event);
    //             break;
    //         case 'journeyDetails':
    //             this.showJourneyDetails(event); 
    //             break;
    //     }
    // }

    // showJourneyDetails(event){
    //     debugger;
    //     const selectedId = event.currentTarget.dataset.id;
    //     this.selectedRecord = this.leads.find(l => l.Id === selectedId);
    //     if (this.selectedRecord) {
    //         this.selectedType = 'Lead';
    //     } else {
    //         // If not found in leads, check in contacts
    //         this.selectedRecord = this.contacts.find(c => c.Id === selectedId);
    //         if (this.selectedRecord) {
    //             this.selectedType = 'Contact';
    //         } else {
    //             this.selectedType = null;
    //         }
    //     }
    //     setTimeout(() => {
    //         this.showJourney = true;
    //         const journeyComp = this.template.querySelector('c-journey-details');
            
    //     }, 0); // wait for render

    // }

    // editDetails(event){
    //     debugger;
    //     const selectedId = event.currentTarget.dataset.id;
    //     this.selectedRecord = this.leads.find(l => l.Id === selectedId);
    //     if (this.selectedRecord) {
    //         this.selectedType = 'Lead';
    //     } else {
    //         // If not found in leads, check in contacts
    //         this.selectedRecord = this.contacts.find(c => c.Id === selectedId);
    //         if (this.selectedRecord) {
    //             this.selectedType = 'Contact';
    //         } else {
    //             this.selectedType = null;
    //         }
    //     }
    //     setTimeout(() => {
    //         this.editLead = true;
    //         const journeyComp = this.template.querySelector('c-edit-Lead');
            
    //     }, 0); // wait for render

    // }
    







    // handleNewLead(){
    //     debugger;
    //     console.log('this.contacts==>'+this.contacts);
    //     console.log('this.leads==>'+this.leads);
    //     const popup = this.template.querySelector('c-lead-popup-component');
    //     this.newLead = true;

    // }

    // handleJourneys(event){
    //     debugger;
    //     const selectedId = event.currentTarget.dataset.id;
    //     this.selectedRecord = this.leads.find(l => l.Id === selectedId);
    //     if (this.selectedRecord) {
    //         this.selectedType = 'Lead';
    //     } else {
    //         // If not found in leads, check in contacts
    //         this.selectedRecord = this.contacts.find(c => c.Id === selectedId);
    //         if (this.selectedRecord) {
    //             this.selectedType = 'Contact';
    //         } else {
    //             this.selectedType = null;
    //         }
    //     }
    //     setTimeout(() => {
    //         this.addJourney = true;
    //         const journeyComp = this.template.querySelector('c-lead-journeys');
            
    //     }, 0); // wait for render
    // }

    //  showToast(title, message, variant) {
    //     this.dispatchEvent(
    //         new ShowToastEvent({
    //             title,
    //             message,
    //             variant
    //         })
    //     );
    // }

    

}