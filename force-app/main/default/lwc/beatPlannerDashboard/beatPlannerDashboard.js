import { LightningElement, track, api, wire } from 'lwc';
import fetchBeatPlanData from '@salesforce/apex/BeatPlannerController.fetchBeatPlanData';
import fetchRelatedAccAndLeads from '@salesforce/apex/BeatPlannerController.fetchRelatedAccAndLeads';
import deleteVisitRec from '@salesforce/apex/BeatPlannerController.deleteVisit';
import createVisit from '@salesforce/apex/BeatPlannerController.createVisit';
import noBeatPlanImg from '@salesforce/resourceUrl/noBeatPlanImg';
import SendForApproval from '@salesforce/resourceUrl/SendForApproval';
import deleteVisit from '@salesforce/resourceUrl/deleteVisit';
import getKpiList from '@salesforce/apex/BeatPlannerController.getKpiList';
// import createNewKpis from '@salesforce/apex/BeatPlannerController.createNewKpis';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import submitForApproval from '@salesforce/apex/BeatPlannerController.submitForApproval';
import { NavigationMixin } from "lightning/navigation";

export default class BeatPlannerDashboard extends NavigationMixin(LightningElement) {

    @track isDesktop = true;
    @track weekWiseBeatPlanData = {};
    @track selectedMonth = '';
    @track formattedMonth = '';
    noBeatPlanImg = noBeatPlanImg;
    SendForApproval = SendForApproval;
    deleteVisit = deleteVisit;
    @track hasBeatPlanData = false;
    @track newBeatPlan = { Start_Date__c: '', End_Date__c: '' };
    @track newKpiList = [];
    @track kpiListName = [];
    @track showWeekBeatPlan = false;
    @track visitList = [];
    @track weeklyBeatData = [];
    @track accountOrLeadSelected = '';

    timeOptions = Array.from({ length: 24 }, (_, i) => {
        const hour = i % 12 === 0 ? 12 : i % 12;
        const period = i < 12 ? 'AM' : 'PM';
        return {
            label: `${hour}:00 ${period}`,
            value: `${hour}:00 ${period}`
        };
    });

    fetchKpiList() {
        getKpiList()
            .then(result => {
                this.kpiListName = result.map((kpi, idx) => ({ label: kpi.Name, index: idx + 1, Id: kpi.Id }));
                this.beatTypeOptions = this.kpiListName.map(kpi => ({ label: kpi.label, value: kpi.Id }));
            })
            .catch(error => {
                console.error('Error fetching KPI list:', error);
            });
    }

    @track showSendApprovalPopUp = false;
    @track sentForApproval = false;
    @track showDeleteVisitPopup = false;
    @track visitId = '';
    sendForApproval() {
        this.showSendApprovalPopUp = true;
        this.sentForApproval = true;
        submitForApproval({ monthlyBeatPlanId: this.monthlyBeatPlanId })
        .then(() => {
            this.dispatchEvent(new ShowToastEvent({title: 'Success',message: 'Submitted for approval successfully.',variant: 'success'}));
        })
        .catch(error => {
            const message = error.body?.message || 'Unknown error';
            this.dispatchEvent(new ShowToastEvent({title: 'Error',message,variant: 'error'}));
        });
    }

    getVisitId(event) {
        debugger;
        this.visitId = event.detail;
        this.showDeleteVisitPopup = true;
    }

    // deleteVisits() {
    //     debugger;
    //     deleteVisitRec({ visitId: this.visitId })
    //         .then(result => {
    //             this.showToast('Success', 'Visit Deleted Successfully', 'success');
    //             this.visitList = this.visitList.filter(visit => visit.Id !== this.visitId);
    //             this.schedularCalendarData = this.visitList.reduce((acc, visit) => {
    //                 const dayOnly = new Date(visit.Visit_Date_Time__c).getUTCDate();
    //                 const name = visit.Account__r?.Name || visit.Lead__r?.LastName || visit.Sales_User__r?.Name || 'Unknown';
    //                 const visitData = { name, id: visit.Id, styleCss: this.isApproved ? 'greyColor' : 'greenColor', crossCss: this.isApproved ? 'greyCross' : 'greenCross' };
    //                 if (!acc[dayOnly]) {
    //                     acc[dayOnly] = [];
    //                 }
    //                 acc[dayOnly].push(visitData);
    //                 return acc;
    //             }, {});
    //             console.log('Schedular Calendar Data:', JSON.stringify(this.schedularCalendarData));
    //             this.showDeleteVisitPopup = false;
    //         })
    //         .catch(error => {
    //             console.error('Error deleting visit:', error);
    //         });
    // }

    deleteVisitRecord() {
        debugger;
        this.showDeleteVisitPopup = true;
    }
    hideDeletePopup() {
        this.showDeleteVisitPopup = false;
    }
    goToBeatPlanner() {
        this.showSendApprovalPopUp = false;
        this.showRoutePlan = false;
        this.loadBeatData();
        this.hasBeatPlanData = true;
    }

    // createVisitRecords() {
    //     debugger;
    //     if (this.newVisitData.visitDate == null || this.newVisitData.visitTime == null || this.newVisitData.Roles_and_KPI__c == null) {
    //         this.showToast('Error', 'Please fill all the required fields', 'error');
    //         return;
    //     }
    //     if (this.newVisitData.visitDate != null && this.newVisitData.visitDate != '') {
    //         const dateValue = new Date(this.newVisitData.visitDate);
    //         const selectedYear = parseInt(this.selectedMonth.split('-')[0], 10);
    //         const selectedMonthIndex = parseInt(this.selectedMonth.split('-')[1], 10);
    //         if (dateValue.getFullYear() !== selectedYear || (dateValue.getMonth() + 1) !== selectedMonthIndex) {
    //             this.showToast('Error', 'Visit Date should be within ' + this.formattedMonth, 'error');
    //             this.newVisitData.visitDate = '';
    //             return;
    //         }
    //     }
    //     const leadOrAcc = this.accountOrLeadSelected;
    //     this.newVisitData = { ...this.newVisitData, [leadOrAcc]: this.selectedAccOrLeadId };
    //     createVisit({ visitRec: this.newVisitData, monthlyBeatPlanId: this.monthlyBeatPlanId, rolesAndKpiId: this.newVisitData.Roles_and_KPI__c })
    //         .then(result => {
    //             if (result) {
    //                 this.showToast('Success', 'Visit Created Successfully', 'success');
    //                 this.newVisitData = {};
    //                 this.visitList = [...this.visitList, result[0]];
    //                 this.schedularCalendarData = this.visitList.reduce((acc, visit) => {
    //                     console.log(visit);
    //                     const dayOnly = new Date(visit.Visit_Date_Time__c).getUTCDate();
    //                     const name = visit.Account__r?.Name || visit.Lead__r?.LastName || visit.Sales_User__r?.Name || 'Unknown';
    //                     const visitData = { name, id: visit.Id, styleCss: this.isApproved ? 'greyColor' : 'greenColor', crossCss: this.isApproved ? 'greyCross' : 'greenCross'};
    //                     if (!acc[dayOnly]) {
    //                         acc[dayOnly] = [];
    //                     }
    //                     acc[dayOnly].push(visitData);
    //                     return acc;
    //                 }, {});
    //                 console.log('Schedular Calendar Data:', JSON.stringify(this.schedularCalendarData));
    //                 this.hideWeekBeatPlanModalPopup();
    //             }
    //         })
    //         .catch(error => {
    //             console.error('Error creating visit:', error);
    //             this.showToast('Error', error.body.message, 'error');
    //         });
    // }

    @track newVisitData = {};
    handleChangeVisit(event) {
        debugger;
        const { name, value, checked } = event.target;

        if (name === 'Night_Stay__c') {
            this.newVisitData[name] = checked;
        } else {
            this.newVisitData[name] = value;
            if (this.newVisitData.visitDate && this.newVisitData.visitTime) {
                const combinedString = `${this.newVisitData.visitDate} ${this.newVisitData.visitTime}`;
                const datetime = new Date(combinedString);
                const isoDateTime = datetime.toISOString();
                this.newVisitData.Visit_Date_Time__c = isoDateTime;
            }
        }
        console.log('New Visit Data:', JSON.stringify(this.newVisitData));
    }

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
    }

    handleSelectedMonth(event) {
        debugger;
        this.selectedMonth = event.detail;
        let [year, month] = this.selectedMonth.split("-");
        month = month.padStart(2, "0");
        let date = new Date(`${year}-${month}-01`);
        let options = { year: 'numeric', month: 'long' };
        this.formattedMonth = date.toLocaleDateString('en-US', options);
        this.loadBeatData();
        this.showRoutePlan = false;
        this.hasBeatPlanData = true;
        this.selectedRoute = '';
    }

    hideSendApprovalPopUp() {
        this.showSendApprovalPopUp = false;
    }

    @track approvalStatus = '';
    @track kpiTargetList = [];
    @track schedularCalendarData = [];
    @track isApproved = false;
    @track isInProgress = false;
    loadBeatData() {
        fetchBeatPlanData({ selectedMonth: this.selectedMonth })
            .then((result) => {
                debugger;
                if (result != null || result != undefined) {
                    this.weekWiseBeatPlanData = result.beatPlan != null ? result.beatPlan : {};
                    this.beatPlanName = this.formattedMonth + (result.beatPlanName != null ? result.beatPlanName : '');
                    this.hasBeatPlanData = this.beatPlanName != null ? true : false;
                    this.visitList = result.visitList.isEmpty ? [] : result.visitList;
                    // this.kpiTargetList = result.kpiList.isEmpty ? [] : result.kpiList;
                    this.kpiTargetList = result?.visitList? [...result.visitList.reduce((map, { Visit_Status__c = 'Others' }) =>
                            map.set(Visit_Status__c, (map.get(Visit_Status__c) || 0) + 1), new Map()
                        )].map(([Visit_Status__c, count]) => ({ Visit_Status__c, count })) : [];
                    this.approvalStatus = result.approvalStatus != null && result.approvalStatus != '' ? result.approvalStatus : 'In Progress';
                    this.isApproved = this.approvalStatus === 'Approved' ? true : false;
                    this.isInProgress = this.approvalStatus === 'In Progress' ? true : false;
                    let updatedData = { ...this.weekWiseBeatPlanData };
                    if (this.approvalStatus != null) {
                        updatedData.approvalStatusClass = this.approvalStatus === 'Approved' ? 'approvedCss' : 'pendingCss';
                        updatedData.approvalButtonClass = this.approvalStatus === 'Approved' ? 'approvedButtonCss' : 'pendingButtonCss';
                        updatedData.iconName = this.approvalStatus === 'Approved' ? 'utility:check' : 'utility:clock';
                        updatedData.submitForApprovalCss = this.isDesktop ? 'submitForApprovalDesktop' : 'submitForApprovalMobile';
                    }
                    const weekMap = new Map();
                    for (const visit of this.visitList) {
                        const week = visit.Weekly_Beat_Plan__r?.Week_Format__c || 'No Week';
                        const status = visit.Visit_Status__c || 'Others';
                        if (!weekMap.has(week)) {
                            weekMap.set(week, new Map());
                        }
                        const statusMap = weekMap.get(week);
                        statusMap.set(status, (statusMap.get(status) || 0) + 1);
                    }
                    this.weeklyBeatData = [...weekMap.entries()].map(([weekName, statusMap], index) => ({
                        slNo: String(index + 1),
                        weekName: `Week ${index + 1} (${weekName})`,
                        statusList: [...statusMap.entries()].map(([label, value]) => ({
                            label, value: String(value), statusClass : label === 'Requested' ? 'tag redColor' : label === 'Accepted' ? 'tag orangeColor' : label === 'Completed' ? 'tag greenColor' : label === 'Cancelled' ? 'tag blackColor' : 'tag blueColor'
                        }))
                    }));

                    this.schedularCalendarData = this.visitList.reduce((acc, visit) => {
                        const visitDate = new Date(visit.Visit_Date_Time__c);
                        const dayOnly = visitDate.getUTCDate(); 
                        const todayDayOnly = new Date().getUTCDate();
                        const today = new Date();
                        today.setHours(0, 0, 0, 0);
                        visitDate.setHours(0, 0, 0, 0);
                        const approvalStatus = visit?.Approval_Status__c || '';
                        const underApproval = visit?.Approval_Status__c ? true : false;
                        const showApprovalButton = dayOnly >= todayDayOnly && visit.Visit_Status__c !== 'Completed' && visit.Visit_Status__c !== 'Cancelled' && visit.Approval_Status__c == null;
                        const name = visit?.Account__r?.Name || visit?.Lead__r?.LastName || visit?.Project__r?.Name || visit?.Sample_Demo__r?.Name || visit?.Opportunity__r?.Name || visit?.Case__r?.CaseNumber || visit.Name;
                        const visitData = { name, id: visit.Id, showApprovalButton, underApproval, approvalStatus, styleCss: visit.Visit_Status__c === 'Requested' ? 'redColor' : visit.Visit_Status__c === 'Accepted' ? 'orangeColor' : visit.Visit_Status__c === 'Completed' ? 'greenColor' : visit.Visit_Status__c === 'Cancelled' ? 'blackColor' : 'blueColor'};
                        if (!acc[dayOnly]) {
                            acc[dayOnly] = [];
                        }
                        acc[dayOnly].push(visitData);
                        return acc;
                    }, {});
                    console.log('Schedular Calendar Data:', JSON.stringify(this.schedularCalendarData));
                    this.weekWiseBeatPlanData = updatedData;
                } else {
                    this.hasBeatPlanData = false;
                    this.weekWiseBeatPlanData = {};
                }
            })
            .catch((error) => {
                console.error('Error:', error);
            });
    }

    redirectToCreateVisitComp(){
        debugger;
        // this[NavigationMixin.Navigate]({
        //     type: 'standard__navItemPage',
        //     attributes: {
        //         apiName: 'Service_Request'
        //     }
        // });
        window.location.href = '/lightning/n/Service_Request?c__key=beatPlanner';
    }
    
    showModalBox() {
        this.fetchKpiList();
        let [year, month] = this.selectedMonth.split("-");
        const startDate = `${this.selectedMonth}-01`;
        const nextMonthDate = new Date(year, Number(month), 1);
        const endDate = nextMonthDate.toISOString().slice(0, 10);
        this.newBeatPlan.Start_Date__c = startDate;
        this.newBeatPlan.End_Date__c = endDate;
    }

    @track selectedAccOrLeadId = '';
    showWeekBeatPlanModalPopup(event) {
        debugger;
        const name = event.target.dataset.objname;
        this.accountOrLeadSelected = (name === 'Account__c') ? 'Account__c' : 'Lead__c';
        this.showWeekBeatPlan = true;
        this.selectedAccOrLeadId = event.target.dataset.id != null ? event.target.dataset.id : '';
        this.selectedData = { ...this.selectedData, selectedAccOrLeadId: this.selectedAccOrLeadId, selectedAccOrLeadName: event.target.dataset.name != null ? event.target.dataset.name : '' };
        console.log('selectedData:', JSON.stringify(this.selectedData));
    }

    hideWeekBeatPlanModalPopup() {
        this.showWeekBeatPlan = false;
    }

    @track showRoutePlan = false;
    @track monthlyBeatPlanId = '';
    // createNewBeatPlanRecord() {
    //     debugger;
    //     if (this.newBeatPlan.Start_Date__c === null || this.newBeatPlan.End_Date__c === null) {
    //         this.showToast('Error', 'Please select Start Date and End Date for ' + this.formattedMonth, 'error');
    //         return;
    //     }
    //     if (this.newKpiList.length === 0) {
    //         this.showToast('Error', 'Please fill the Targets', 'error');
    //         return;
    //     } else {
    //         const selectedKpis = this.newKpiList.map(kpi => kpi.Roles_and_KPI__c);
    //         this.beatTypeOptions = this.beatTypeOptions.filter(kpi => selectedKpis.includes(kpi.value));
    //     }
    //     this.showRoutePlan = true;
    //     this.hasBeatPlanData = true;
    //     this.schedularCalendarData = [];
    //     this.visitList = [];

    //     createNewKpis({ kpiList: this.newKpiList, beatPlan: this.newBeatPlan })
    //         .then(result => {
    //             if (result) {
    //                 this.showToast('Success', 'Beat Plan Created Successfully', 'success');
    //                 const salesUserName = result[0].Sales_User__r?.Name || '';
    //                 this.monthlyBeatPlanId = result[0].Id;
    //                 this.beatPlanName = `${this.formattedMonth} Beat_Plan - ${result[0].Name} - ${salesUserName}`;
    //                 this.hasBeatPlanData = this.beatPlanName != null ? true : false;
    //                 this.kpiTargetList = result[0].KPI_Targets__r.isEmpty ? [] : result[0].KPI_Targets__r;
    //             }
    //         })
    //         .catch(error => {
    //             this.showToast('Error', error.body.message, 'error');
    //         });
    // }

    // handleChangeNewBeatPlan(event) {
    //     debugger;
    //     const { name, value, dataset: { id: kpiId } } = event.target;
    //     if (name === 'targetNames') {
    //         const kpi = { Roles_and_KPI__c: kpiId, Target_Count__c: value };
    //         this.newKpiList = this.newKpiList.some(k => k.Roles_and_KPI__c === kpiId)
    //             ? this.newKpiList.map(k => k.Roles_and_KPI__c === kpiId ? { ...k, Target_Count__c: value } : k)
    //             : [...this.newKpiList, kpi];
    //     } else {
    //         this.newBeatPlan[name] = value;
    //     }
    //     console.log('New Beat Plan:', JSON.stringify(this.newBeatPlan));
    //     console.log('New KPI List:', JSON.stringify(this.newKpiList));
    // }

    @track selectedRoute = '';
    @track leadList = [];
    @track showClientLeadList = false;
    @track selectedData = {};
    routeChange(event) {
        debugger;
        this.selectedRoute = event.detail.recordId;
        fetchRelatedAccAndLeads({ selectedRoute: this.selectedRoute })
            .then(result => {
                if (result) {
                    const parsedData = JSON.parse(result);
                    this.clientList = parsedData.accList.length > 0 ? parsedData.accList : [];
                    this.leadList = parsedData.leadList.length > 0 ? parsedData.leadList : [];
                    this.selectedData = { selectedRoute: this.selectedRoute, selectedRouteName: parsedData.routeList[0].Name != null ? parsedData.routeList[0].Name : '' };
                    this.newVisitData = { ...this.newVisitData, Route__c: this.selectedRoute };
                    this.showClientLeadList = this.selectedRoute !== '' && this.selectedRoute !== undefined;
                }
            })
            .catch(error => {
                console.error('Error fetching related accounts and leads:', error);
            });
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