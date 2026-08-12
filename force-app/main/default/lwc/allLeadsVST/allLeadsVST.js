import { LightningElement,track } from 'lwc';

export default class AllLeadsVST extends LightningElement {

      @track isDspLead =true;
      @track isCSivajiLead=true;

     dspLeads = [
  {
    sNo: 1,
    name: 'Amit Sharma',
    email: 'amit.sharma@example.com',
    phone: '+91-9876543210',
    leadSource: 'dsp',
    company: 'TechNova Solutions',
    leadStatus: 'New'
  },
  {
    sNo: 2,
    name: 'Priya Verma',
    email: 'priya.verma@example.com',
    phone: '+91-9123456780',
    leadSource: 'dsp',
    company: 'GreenLeaf Marketing',
    leadStatus: 'Contacted'
  },
  {
    sNo: 3,
    name: 'Rohan Mehta',
    email: 'rohan.mehta@example.com',
    phone: '+91-9988776655',
    leadSource: 'dsp',
    company: 'BrightEdge Tech',
    leadStatus: 'Qualified'
  },
  {
    sNo: 4,
    name: 'Sneha Kapoor',
    email: 'sneha.kapoor@example.com',
    phone: '+91-9876501234',
    leadSource: 'dsp',
    company: 'Spark Innovations',
    leadStatus: 'Proposal Sent'
  },
  {
    sNo: 5,
    name: 'Vikram Desai',
    email: 'vikram.desai@example.com',
    phone: '+91-9812345678',
    leadSource: 'dsp',
    company: 'Quantum Creations',
    leadStatus: 'Contacted'
  },
  {
    sNo: 6,
    name: 'Anjali Nair',
    email: 'anjali.nair@example.com',
    phone: '+91-9900123456',
    leadSource: 'dsp',
    company: 'BlueWave Technologies',
    leadStatus: 'New'
  },
  {
    sNo: 7,
    name: 'Karan Malhotra',
    email: 'karan.malhotra@example.com',
    phone: '+91-9955443322',
    leadSource: 'dsp',
    company: 'NovaEdge Pvt Ltd',
    leadStatus: 'Follow Up'
  },
  {
    sNo: 8,
    name: 'Meera Joshi',
    email: 'meera.joshi@example.com',
    phone: '+91-9876123456',
    leadSource: 'dsp',
    company: 'FutureGen Corp',
    leadStatus: 'Qualified'
  },
  {
    sNo: 9,
    name: 'Arjun Rao',
    email: 'arjun.rao@example.com',
    phone: '+91-9765432109',
    leadSource: 'dsp',
    company: 'SkyHigh Systems',
    leadStatus: 'Proposal Sent'
  },
  {
    sNo: 10,
    name: 'Divya Singh',
    email: 'divya.singh@example.com',
    phone: '+91-9856743210',
    leadSource: 'dsp',
    company: 'Zenith Analytics',
    leadStatus: 'Closed Won'
  }
];

 cSivajiLeads = [
  {
    sNo: 1,
    name: 'Rajeev Reddy',
    email: 'rajeev.reddy@example.com',
    phone: '+91-9898123456',
    leadSource: 'Chatrapathi Sivaji',
    company: 'Phoenix Technologies',
    leadStatus: 'New'
  },
  {
    sNo: 2,
    name: 'Neha Suresh',
    email: 'neha.suresh@example.com',
    phone: '+91-9123009876',
    leadSource: 'Chatrapathi Sivaji',
    company: 'Pixel Edge Pvt Ltd',
    leadStatus: 'Contacted'
  },
  {
    sNo: 3,
    name: 'Manoj Pillai',
    email: 'manoj.pillai@example.com',
    phone: '+91-9988332211',
    leadSource: 'Chatrapathi Sivaji',
    company: 'Infoworks India',
    leadStatus: 'Qualified'
  },
  {
    sNo: 4,
    name: 'Kavya Iyer',
    email: 'kavya.iyer@example.com',
    phone: '+91-9845123450',
    leadSource: 'Chatrapathi Sivaji',
    company: 'SoftLink Solutions',
    leadStatus: 'Proposal Sent'
  },
  {
    sNo: 5,
    name: 'Siddharth Jain',
    email: 'siddharth.jain@example.com',
    phone: '+91-9812003344',
    leadSource: 'Chatrapathi Sivaji',
    company: 'NextGen Innovations',
    leadStatus: 'Follow Up'
  },
  {
    sNo: 6,
    name: 'Pooja Rathi',
    email: 'pooja.rathi@example.com',
    phone: '+91-9966554433',
    leadSource: 'Chatrapathi Sivaji',
    company: 'Inspire Networks',
    leadStatus: 'New'
  },
  {
    sNo: 7,
    name: 'Harish Kumar',
    email: 'harish.kumar@example.com',
    phone: '+91-9911223344',
    leadSource: 'Chatrapathi Sivaji',
    company: 'Trinity Tech Labs',
    leadStatus: 'Qualified'
  },
  {
    sNo: 8,
    name: 'Ananya Das',
    email: 'ananya.das@example.com',
    phone: '+91-9877665544',
    leadSource: 'Chatrapathi Sivaji',
    company: 'Visionary Ventures',
    leadStatus: 'Contacted'
  },
  {
    sNo: 9,
    name: 'Rakesh Singh',
    email: 'rakesh.singh@example.com',
    phone: '+91-9733557799',
    leadSource: 'Chatrapathi Sivaji',
    company: 'Elevate Software',
    leadStatus: 'Proposal Sent'
  },
  {
    sNo: 10,
    name: 'Tanvi Menon',
    email: 'tanvi.menon@example.com',
    phone: '+91-9822334455',
    leadSource: 'Chatrapathi Sivaji',
    company: 'SmartCore India',
    leadStatus: 'Closed Won'
  }
];
}