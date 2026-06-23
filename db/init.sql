CREATE TABLE IF NOT EXISTS employee (
    employee_id  BIGSERIAL    PRIMARY KEY,
    name         VARCHAR(100) NOT NULL,
    email        VARCHAR(150),
    gender       VARCHAR(10),
    designation  VARCHAR(100)
);

SELECT setval(pg_get_serial_sequence('employee', 'employee_id'), 1, false);

INSERT INTO employee (name, email, gender, designation) VALUES
    ('Aarav Sharma',     'aarav.sharma@nagp.com',     'Male',   'Software Engineer'),
    ('Priya Verma',      'priya.verma@nagp.com',      'Female', 'Senior Software Engineer'),
    ('Rohan Mehta',      'rohan.mehta@nagp.com',      'Male',   'Tech Lead'),
    ('Isha Gupta',       'isha.gupta@nagp.com',       'Female', 'QA Engineer'),
    ('Vikram Singh',     'vikram.singh@nagp.com',     'Male',   'DevOps Engineer'),
    ('Neha Kapoor',      'neha.kapoor@nagp.com',      'Female', 'Product Manager'),
    ('Arjun Nair',       'arjun.nair@nagp.com',       'Male',   'Software Engineer'),
    ('Kavya Iyer',       'kavya.iyer@nagp.com',       'Female', 'Data Engineer'),
    ('Karan Malhotra',   'karan.malhotra@nagp.com',   'Male',   'Solution Architect'),
    ('Ananya Reddy',     'ananya.reddy@nagp.com',     'Female', 'UX Designer'),
    ('Rahul Joshi',      'rahul.joshi@nagp.com',      'Male',   'Software Engineer'),
    ('Sneha Pillai',     'sneha.pillai@nagp.com',     'Female', 'Scrum Master'),
    ('Aditya Rao',       'aditya.rao@nagp.com',       'Male',   'Senior Software Engineer'),
    ('Meera Bansal',     'meera.bansal@nagp.com',     'Female', 'Business Analyst'),
    ('Siddharth Khanna', 'siddharth.khanna@nagp.com', 'Male',   'Engineering Manager'),
    ('Pooja Desai',      'pooja.desai@nagp.com',      'Female', 'QA Lead'),
    ('Manish Agarwal',   'manish.agarwal@nagp.com',   'Male',   'Cloud Engineer'),
    ('Riya Chawla',      'riya.chawla@nagp.com',      'Female', 'Software Engineer'),
    ('Nikhil Saxena',    'nikhil.saxena@nagp.com',    'Male',   'Database Administrator'),
    ('Tanvi Shetty',     'tanvi.shetty@nagp.com',     'Female', 'Senior QA Engineer');
