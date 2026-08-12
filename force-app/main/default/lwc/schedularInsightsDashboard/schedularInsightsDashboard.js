import { LightningElement,wire,track} from 'lwc';
import getTableData from '@salesforce/apex/SchedulerInsightsController.getTableData';
import noBeatPlanImg from '@salesforce/resourceUrl/noBeatPlanImg';

export default class SchedularInsightsDashboard extends LightningElement {

    tableData = [];
    @track paginatedTravelInsightsRecs = [];
    selectedTab = 'Beat Status';
    @track isDesktop = true;
    @track formattedMonth;
    @track currUser;
    @track kpiList = [{ id: 1, label: 'Site Visit', value: 10, total: 12, bgColor: 'background-color: #7DC37D' }, { id: 2, label: 'CP Visit', value: 10, total: 10, bgColor: 'background-color: #FFBB46' }, { id: 3, label: 'New Partner', value: 1, total: 2, bgColor: 'background-color: #B7AAFF' }, { id: 4, label: 'Other KPI', value: 70, total: 80, bgColor: 'background-color:#D5A9FF' }];
    // @track schedulerInsightData = { 
    //     beatPlanName: this.formattedMonth + " - " + this.currUser,
    //     createdDate:"2023-08-02",
    //     approvedBy:"Chandan Kumar",
    //     approvalStatus: "Pending",
    //     beatPlanId: "1234"};
    get beatPlanName() {
        return `${this.formattedMonth || ''} - ${this.currUser || ''}`;
    }
    noBeatPlanImg = noBeatPlanImg;
    @track selectedTabValue = 'tab1'; 
    @track hasBeatPlanData = false;
    @track taskList=[];
    @track hasTasks=false;

    connectedCallback() {
        this.checkScreenSize();
        window.addEventListener('resize', this.checkScreenSize.bind(this));
        
        // this.schedulerInsightData = {
        //     ...this.schedulerInsightData, 
        //     approvalStatusClass: this.schedulerInsightData.approvalStatus === 'Approved' ? 'approvedCss' : 'pendingCss',
        //     approvalButtonClass: this.schedulerInsightData.approvalStatus === 'Approved' ? 'approvedButtonCss' : 'pendingButtonCss',
        //     iconName: this.schedulerInsightData.approvalStatus === 'Approved' ? 'utility:check' : 'utility:clock'
        // };
    }

    handleSelectedMonth(event) {
        debugger;
        this.selectedMonth = event.detail;
        let [year, month] = this.selectedMonth.split("-");
        month = month.padStart(2, "0");
        let date = new Date(`${year}-${month}-01`);
        let options = { year: 'numeric', month: 'long' };
        this.formattedMonth = date.toLocaleDateString('en-US', options);
        this.fetchOnLoadData();
    }

    @track visitList = [];
    fetchOnLoadData() {
        debugger;
        getTableData({ selectedMonth: this.selectedMonth })
        .then(result => {
            this.currUser = result?.currUser;
            this.hasBeatPlanData = result?.visitList?.length > 0 ? true : false;
            this.hasTasks=result?.taskList?.length > 0 ? true : false;
            this.visitList = result?.visitList || [];
            this.taskList = result?.taskList || [];
            
            const statusColorMap={
                'Completed':'#a8e6a1',
                'Open':'#d3d3d3',
                'Requested':'#a0b8ff',
                'Accepted':'#a9f3ca',
                'Cancelled':'#f88a8a',
                'Postponed':'#f7f79a',
                'Follow-up':'#ffc78a'
            };
            const colorMap = {
                'Sampling': '#7DC37D',
                // 'Supervision': '#FFBB46',
                // 'Complaint': '#8fbcbc',
                // 'Training': '#D5A9FF',
                // 'Testing': '#5BC0EB',
                // 'Dealer Visit': '#ff8f66',
                // 'Sales': '#3db2c2',
                'Opportunity Followup': '#FFBB46',
                'Periodic Visit': '#8fbcbc',
                'Branding Activity': '#D5A9FF',
                'Marketing Activity': '#5BC0EB',
                'Enquiry Followup': '#ff8f66',
                'Case Complaint': '#3db2c2',
                'Payment Collection': '#ACBF69',
                'Others': '#f5a3a3'
            };
            

            // Dynamically initialize kpiMap and a visit count tracker
            const visitCounts = {};
            const kpiMap = new Map();

            Object.entries(colorMap).forEach(([label, color]) => {
                visitCounts[label] = 0;
                kpiMap.set(label, {
                    label,
                    value: 0,
                    total: 0,
                    bgColor: `background-color: ${color}`
                });
            });

            // Tally visits
            this.visitList.forEach(visit => {
                const type = visit.Visit_Type__c || 'Others';
                const key = colorMap.hasOwnProperty(type) ? type : 'Others';

                visitCounts[key] += 1;
                if (visit.Visit_Status__c === 'Completed') {
                    const item = kpiMap.get(key);
                    item.value += 1;
                }
            });

            // Final KPI list with `total` from the visit count tracker
            this.kpiList = Array.from(kpiMap.values()).map(item => ({
                ...item,
                total: visitCounts[item.label]
            }));
            
            this.taskList=this.taskList.map((task,index)=>({
                ...task,
                SNo:index+1,
                statusBgColor:`background-color: ${statusColorMap[task.Status]}`,
                ClientName: task.What?.Name ? task.What.Name : task.Who?.Name ? task.Who.Name : ''
            }));
            this.visitList=this.visitList.map((visit,index)=>({
                ...visit,
                SNo:index+1,
                Visit_Date_Time__c:visit.Visit_Date_Time__c.substring(0,10)+' '+visit.Visit_Date_Time__c.substring(11,16),
                bgColor: `background-color: ${colorMap[visit.Visit_Type__c]}`,
                statusBgColor:`background-color: ${statusColorMap[visit.Visit_Status__c]}`,
                ClientName: visit.Account__r?.Name ? visit.Account__r.Name 
                : visit.Opportunity__r?.Name ? visit.Opportunity__r.Name 
                : visit.Sample_Demo__r?.Name ? visit.Sample_Demo__r.Name 
                : visit.Lead__r?.Name ? visit.Lead__r.Name 
                : visit.Project__r?.Name ? visit.Project__r.Name 
                : visit.Case__r?.Contact?.Name ? visit.Case__r.Contact.Name 
                : visit.Case__r?.Project__r?.Name ? visit.Case__r.Project__r.Name 
                : visit.Case__r?.Account?.Name ? visit.Case__r.Account.Name 
                : visit.Case__r?.SuppliedName ? visit.Case__r.SuppliedName 
                : visit.Case__r?.CaseNumber ? visit.Case__r.CaseNumber
                : ''
            }));
            this.totalVisits = result?.visitList?.length > 0 ? result.visitList.length : 0;
            this.tableData = result?.oppList?.map((row, index) => ({ ...row, sn : index + 1, statusClass: this.getStatusClass(row.status) })) || [];
            console.log('tableData ==> ', this.tableData);
            setTimeout(() => {
                const pagination = this.template.querySelector('c-custom-pagination-comp');
                if (pagination) pagination.setPagination(5);
            });

            console.log('visitList ==> ', this.visitList);
            console.log('kpiList ==> ', this.kpiList);
        })
        .catch(error => {
            console.error('Error fetching table data:', error);
        });
    }

    disconnectedCallback() {
        window.removeEventListener('resize', this.checkScreenSize.bind(this));
    }

    checkScreenSize() {
        debugger;
        this.isDesktop = window.innerWidth >= 768;
    }

    getStatusClass(status) {
        switch (status) {
            case 'Ongoing':
                return 'color : #FF6F32; background-color:#FDE9A6;';
            case 'New':
                return 'color : #5917E7; background-color:#E9E3FF;';
            case 'Completed':
                return 'color : #498D0C; background-color:#E1FAE1;';
            default:
                return 'slds-badge';
        }
    }

    summaryCards = [
        { id: 1, title: 'July 2023', value: '', style: 'background-color:#6CA1E9' },
        { id: 2, title: 'Site Visit', value: '10/12', style: 'background-color:#7DC37D' },
        { id: 3, title: 'CP Visit', value: '10/10', style: 'background-color:#FFBB46' },
        { id: 4, title: 'New Partner', value: '1/2', style: 'background-color:#B7AAFF' },
        { id: 5, title: 'Other KPI', value: '70/80', style: 'background-color:#D5A9FF' }
    ].map(card => {
        let [num, den] = card.value?.split('/') || [0, 1];
        let percentage = (parseInt(num, 10) / parseInt(den, 10)) * 100;
        return {
            ...card,
            percentage: percentage.toFixed(0),
            dasharray: `${percentage.toFixed(0)}, 100`
        };
    });

    @track showVisits = true;
    handleTabChange(event) {
        debugger;
        const selectedTab = event.target.value;
        console.log('Selected Tab:', selectedTab);
        if (selectedTab === 'tab1') {
            this.showVisits = true;
             this.fetchOnLoadData();
              setTimeout(() => {
            const pagination = this.template.querySelector('c-custom-pagination-comp');
            if (pagination) pagination.setPagination(5);
        });
            console.log('Tab 1 logic triggered');
        } else if (selectedTab === 'tab2') {
            console.log('Tab 2 logic triggered');
            this.fetchOnLoadData();
            this.showVisits = false;
            setTimeout(() => {
            const pagination = this.template.querySelector('c-custom-pagination-comp');
            if (pagination) pagination.setPagination(5);
        });
        console.log('taskList =====> ',this.taskList);
         
        
        }
    }

    tabChange(event){
        debugger;

    }

    jobPaginationCallback(event) {
        debugger;
        this.paginatedTravelInsightsRecs = event.detail.recordToDisplay;
        console.log('schedulerInsightData' + JSON.stringify(this.schedulerInsightData));
        console.log('formattedMonth' + JSON.stringify(this.formattedMonth));
        console.log('currUser' + JSON.stringify(this.currUser));
    }
}