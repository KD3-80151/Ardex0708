import { LightningElement, track, wire } from 'lwc';
import fetchTravelInsights from '@salesforce/apex/TravelInsightsController.fetchTravelInsights';
import noDataImg from '@salesforce/resourceUrl/noDataImg';

export default class TravelInsightsDashboard extends LightningElement {
    @track selectedMonth = '';
    @track paginatedTravelInsightsRecs = [];
    @track selectedTravelInsight = {};
    @track isDesktop = true;
    noDataImg = noDataImg;

    connectedCallback() {
        this.checkScreenSize();
        window.addEventListener('resize', this.checkScreenSize.bind(this));
    }

    disconnectedCallback() {
        window.removeEventListener('resize', this.checkScreenSize.bind(this));
    }

    checkScreenSize() {
        debugger;
        this.isDesktop = window.innerWidth >= 768;
        // this.selectedTravelInsight = {...this.selectedTravelInsight, submitForApprovalCss: this.isDesktop ? 'submitForApprovalDesktop' : 'submitForApprovalMobile'};
        
            setTimeout(() => {
                const pagination = this.template.querySelector('c-custom-pagination-comp');
                if (pagination) pagination.setPagination(5);
            });
        
    }

    @track formattedMonth = '';
    handleSelectedMonth(event) {
        debugger;
        this.selectedMonth = event.detail;
        let [year, month] = this.selectedMonth.split("-");
        month = month.padStart(2, "0");
        let date = new Date(`${year}-${month}-01`);
        let options = { year: 'numeric', month: 'long' };
        this.formattedMonth = date.toLocaleDateString('en-US', options);
    }

    @track hasTravelDetails = false;
    @wire(fetchTravelInsights, { selectedMonth: '$selectedMonth' })
    wiredInsights({ error, data }) {
        if (data) {
            debugger;
            this.selectedTravelInsight = JSON.parse(data);
            if(this.selectedTravelInsight?.travelDetails && this.selectedTravelInsight?.travelDetails.length > 0){ 
                this.hasTravelDetails = true;
                setTimeout(() => {
                    const pagination = this.template.querySelector('c-custom-pagination-comp');
                    if (pagination) pagination.setPagination(5);
                });
               try{
                 if (this.selectedTravelInsight?.travelDetails) {
                    this.selectedTravelInsight = {...this.selectedTravelInsight, 
                        travelInsName : this.formattedMonth + ' - ' + (this.selectedTravelInsight.travelInsName != null ? this.selectedTravelInsight.travelInsName : ''),
                        // approvalStatusClass: this.selectedTravelInsight.approvalStatus === 'Approved' ? 'approvedCss' : 'pendingCss', 
                        // approvalButtonClass: this.selectedTravelInsight.approvalStatus === 'Approved' ? 'approvedButtonCss' : 'pendingButtonCss', 
                        // iconName: this.selectedTravelInsight.approvalStatus === 'Approved' ? 'utility:check' : 'utility:clock',
                        // submitForApprovalCss: this.isDesktop ? 'submitForApprovalDesktop' : 'submitForApprovalMobile',
                        // approvalStatusClass: travel.approvalStatus === 'Approved' ? 'travelApprovedCss' : travel.approvalStatus === 'Under Approval' ? 'travelUnderApprovalCss' : 'travelPendingCss',  
                        travelDetails: this.selectedTravelInsight.travelDetails.map(travel => { return {...travel, 
                            startTimeOnly: travel.startDate!=''?travel.startDate.split(',')[1].trim():'',
                            endTimeOnly: travel.endDate!=''?travel.endDate.split(',')[1].trim():'',
                            startDateOnly: travel.startDate!=''?travel.startDate.split(',')[0]:''
                            
                        }})
                    };
                    console.log(this.selectedTravelInsight.travelDetails);
                        
                }
            }catch(e){
                    console.log('Error occured inside travel details',e);
                }
            }else{
                this.hasTravelDetails = false;
            }
            
        } else if (error) {
            console.error('Wire error:', error);
        }
    }

     formatTime(dateTimeStr) {
        debugger;
        if (!dateTimeStr) return '';
        const date = new Date(dateTimeStr);
        const value=new Intl.DateTimeFormat('en-US', {
            hour: '2-digit',
            minute: '2-digit',
            hour12: true
        }).format(date);
        console.log(value)
        return new Intl.DateTimeFormat('en-US', {
            hour: '2-digit',
            minute: '2-digit',
            hour12: true
        }).format(date);
    }

    formatDate(dateTimeStr) {
        debugger;
    if (!dateTimeStr) return '';
    const date = new Date(dateTimeStr);
    return new Intl.DateTimeFormat('en-GB', {
        year: 'numeric',
        month: 'short',
        day: '2-digit'
    }).format(date); 
}

    jobPaginationCallback(event) {
        debugger;
        this.paginatedTravelInsightsRecs = event.detail.recordToDisplay;
    }
}