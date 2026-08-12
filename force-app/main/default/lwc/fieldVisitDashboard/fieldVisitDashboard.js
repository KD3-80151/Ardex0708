import { LightningElement, track } from 'lwc';
import getFullData from '@salesforce/apex/FieldVisitTableController.getFullData';
import getAccProjectData from '@salesforce/apex/FieldVisitTableController.getAccProjectData';

export default class FieldVisitDashboard extends LightningElement {
    @track mapMarkers = [];
    @track mapCenter = {
        location: {
            Latitude: 12.9352,
            Longitude: 77.6142
        }
    };

    @track mapOptions = {
        'disableDefaultUI': true,
        'disableDoubleClickZoom': false
    };

    @track totalProspects = 0;
    @track existingToBusiness = 0;
    @track newToBusiness = 0;
    @track lostclients = 0;
    @track testingCases = 0;
    @track trainingCases = 0;
    @track samplingCases = 0;
    @track totalCases = 0;

    @track selectedCategory = null;
    @track searchTerm = '';
    @track isSalesOrCTSLogged = false;

    hasRendered = false;

    connectedCallback() {
        debugger;
        this.fetchLocationData();
        // this.mapMarkers = [
        //     {
        //         location: {
        //             Latitude: 12.8901,
        //             Longitude: 77.5790
        //         },
        //         title: 'Kothnur',
        //         description: 'Assigned Area - Kothnur',
        //         icon: 'standard:account'
        //     },
        //     {
        //         location: {
        //             Latitude: 12.9103,
        //             Longitude: 77.6400
        //         },
        //         title: 'Haralur',
        //         description: 'Assigned Area - Haralur',
        //         icon: 'standard:account'
        //     }
        // ];

        // if (navigator.geolocation) {
        //     navigator.geolocation.getCurrentPosition(position => {
        //         const lat = position.coords.latitude;
        //         const lng = position.coords.longitude;

        //         this.mapMarkers = [
        //             ...this.mapMarkers,
        //             {
        //                 location: {
        //                     Latitude: lat,
        //                     Longitude: lng
        //                 },
        //                 title: 'My Location',
        //                 icon: 'utility:location',
        //                 description: 'You are here'
        //             }
        //         ];

        //         this.mapCenter = {
        //             location: {
        //                 Latitude: lat,
        //                 Longitude: lng
        //             }
        //         };
        //     });
        // }
        //
        // if(!this.isSalesOrCTSLogged){
            getFullData({ category: 'Total Opportunities' }).then(result=>{
                this.totalProspects=result.length
            }).catch(error=>{console.log(error)})

            getFullData({ category: 'Converted Leads' }).then(result=>{
                this.existingToBusiness=result.length
            }).catch(error=>{console.log(error)}) 

            getFullData({ category: 'New Leads' }).then(result=>{
                this.newToBusiness=result.length
            }).catch(error=>{console.log(error)})

            getFullData({ category: 'Lost Opportunities' }).then(result=>{
                this.lostclients=result.length
            }).catch(error=>{console.log(error)})
        // }else{
            getFullData({ category: 'Total Cases' }).then(result=>{
                this.totalCases = result.length;
                this.samplingCases = result.filter(caseObj=>caseObj.RecordType === 'On_site_Sampling').length;
                this.trainingCases = result.filter(caseObj=>caseObj.RecordType === 'On_site_Training').length;
                this.testingCases = result.filter(caseObj=>caseObj.RecordType === 'On_site_Testing').length;
            }).catch(error=>{console.log(error)})
        // }
    }
    fetchLocationData(){
        debugger;
        getAccProjectData()
        .then(result => {
            if (result) {
                const { accList, projectList,isSalesOrCTSLogged } = result;
                this.isSalesOrCTSLogged = isSalesOrCTSLogged;

                const accountMarkers = accList?.map(acc => ({
                    location: {
                        Latitude: acc.BillingLatitude,
                        Longitude: acc.BillingLongitude
                    },
                    title: acc.Name,
                    description: `Account - ${acc.Name}`,
                    icon: 'standard:location'
                })) || [];

                const projectMarkers = projectList?.map(proj => ({
                    location: {
                        Latitude: proj.Project_GeoLocation__Latitude__s,
                        Longitude: proj.Project_Location__Longitude__s
                    },
                    title: proj.Name,
                    description: `Project - ${proj.Name}`,
                    icon: 'standard:location'
                })) || [];

                this.mapMarkers = [...accountMarkers, ...projectMarkers];

                // if (this.mapMarkers.length > 0) {
                //     this.mapCenter = {
                //         location: {
                //             Latitude: this.mapMarkers[0].location.Latitude,
                //             Longitude: this.mapMarkers[0].location.Longitude
                //         }
                //     };
                // }
            }
        })
        .catch(error => {
            console.error('Error fetching account/project data:', error);
        });
    }
    // Please do not make any changes in this renderedCallback
    renderedCallback() {
        if (this.hasRendered) {
            return;
        }
        this.hasRendered = true;
        const style = document.createElement('style');
        style.innerText = `
            .slds-map:before {
                padding-top: 0 !important;
            }
            .slds-map {
            min-width: 0 !important;
            }
            .slds-map iframe {
            border-radius: 8px !important;
            }
        `;
        this.template.appendChild(style);
    }

    handleCardClick(event) {
        debugger;
        const selected = event.currentTarget.dataset.category;
        this.selectedCategory = selected;
    }

    handleBack() {
        debugger;
        this.selectedCategory = null;
        this.searchTerm='';
    }

   get categoryIcon() {
    switch (this.selectedCategory) {
        // Opportunities & Leads
        case 'Total Opportunities':
            return 'action:new_lead';
        case 'Converted Leads':
            return 'action:new_case';
        case 'New Leads':
            return 'action:new_person_account';
        case 'Lost Opportunities':
            return 'action:remove_relationship';

        // Cases
        case 'Total Cases':
            return 'standard:case';
        case 'Testing Cases':
            return 'standard:case';
        case 'Training Cases':
            return 'standard:case';
        case 'Sampling Cases':
            return 'standard:case';

        default:
            return 'standard:default';
    }
}

    // chenchulakshmi Search functionality
    handleSearch(event){
        debugger;
        this.searchTerm= event.target.value;
    }
    //Count of category records

    
}