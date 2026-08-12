import { LightningElement,track,api,wire } from 'lwc';
// import searchJourneys from '@salesforce/apex/leadController.searchJourneys';
// import modal from "@salesforce/resourceUrl/QuickActionCSS";
// import { loadStyle } from "lightning/platformResourceLoader";
// import { NavigationMixin } from 'lightning/navigation';
export default class JourneyDetails  extends NavigationMixin(LightningElement) {

//     @api selectedRecord;
//     @api selectedType;
//     @track nonConvertedJourneys = [];
//     @track convertedJourneys = [];
    

//     get journeyList() {
//         return this.selectedRecord?.Journeys__r || [];
//     }

//     connectedCallback() {
//         debugger;
//         loadStyle(this, modal);

//         if(this.selectedRecord != null){
//             console.log('this.selectedRecord==>'+this.selectedRecord);
//              console.log('this.selectedType==>'+this.selectedType);
//              this.getJourneyDetails();
//          }
    
//     }

//     getJourneyDetails() {
//     debugger;

//     searchJourneys({ 
//         recordId: this.selectedRecord.Id, 
//         selectedType: this.selectedType 
//     })
//     .then((result) => {
//         const nonConverted = [];
//         const converted = [];

//         result.forEach(journey => {
//             // Optional: Prepare comma-separated product names if available
//             const products = journey.Product_Interested_Ins__r || [];
//             journey.productNames = products.map(p => p.Product__r?.Name).filter(Boolean).join(', ');

//             // Bifurcation
//             if (journey.Status__c == 'Convert' || journey.Status__c == 'Not interested' || journey.Status__c == 'Rejected') {
//                 converted.push(journey);
//             } else {
//                 nonConverted.push(journey);
//             }
//         });

//         this.nonConvertedJourneys = nonConverted;
//         this.convertedJourneys = converted;

//         console.log('Non-Converted Journeys:', this.nonConvertedJourneys);
//         console.log('Converted Journeys:', this.convertedJourneys);
//     })
//     .catch(error => {
//         console.error('Apex call failed:', error);
//     });
// }


//     // Handle click on Journey row and open record in new tab
//     handleJourneyClick(event) {
//         const journeyId = event.currentTarget.dataset.id;
        
//         // Construct full URL and open in new tab
//         const baseUrl = window.location.origin;
//         const url = `${baseUrl}/${journeyId}`;
//         window.open(url, '_blank');
//     }



//     closePopup() {
//         debugger;
        
//          this.dispatchEvent(new CustomEvent('closepopup'));
         
         
//      }

}